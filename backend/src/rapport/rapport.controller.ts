import { Controller, Get, UseGuards, Request, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository, DataSource } from 'typeorm';
import { JwtAuthGuard } from '../auth/guards/jwt-auth.guard';
import { RolesGuard } from '../auth/guards/roles.guard';
import { Roles } from '../auth/decorators/roles.decorator';
import { User } from '../users/entities/user.entity';
import { ConfigService } from '@nestjs/config';

// Jours de la semaine en français
const JOURS_FR = ['Dimanche', 'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi'];

interface Semaine {
  debut: string;
  fin: string;
}

function calculerSemaine(): { monday: Date; sunday: Date; prevMonday: Date; prevSunday: Date } {
  const now = new Date();
  const dayOfWeek = now.getDay() || 7;
  const monday = new Date(now);
  monday.setDate(now.getDate() - dayOfWeek + 1);
  monday.setHours(0, 0, 0, 0);
  const sunday = new Date(monday);
  sunday.setDate(monday.getDate() + 6);
  sunday.setHours(23, 59, 59, 999);
  const prevMonday = new Date(monday);
  prevMonday.setDate(monday.getDate() - 7);
  const prevSunday = new Date(sunday);
  prevSunday.setDate(sunday.getDate() - 7);
  return { monday, sunday, prevMonday, prevSunday };
}

@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('marchand', 'producteur', 'cooperateur', 'identificateur', 'institution')
@Controller('rapport')
export class RapportController {
  private readonly logger = new Logger(RapportController.name);

  constructor(
    @InjectRepository(User) private userRepo: Repository<User>,
    private dataSource: DataSource,
    private config: ConfigService,
  ) {}

  @Get('hebdo')
  async getRapportHebdo(@Request() req: any) {
    const userId = req.user?.sub || req.user?.id;
    const user = await this.userRepo.findOne({ where: { id: userId } });
    const role = user?.role || '';

    const { monday, sunday, prevMonday, prevSunday } = calculerSemaine();

    // ── Données wallet (tous les acteurs) ─────────────────────────
    let walletVentes = 0;
    let walletDepenses = 0;
    let walletVentesPrev = 0;

    try {
      const [walletVentesRow] = await this.dataSource.query(
        `SELECT COALESCE(SUM(amount),0) as total FROM wallet_transactions
         WHERE user_id = $1 AND type = 'credit' AND created_at >= $2 AND created_at <= $3`,
        [userId, monday.toISOString(), sunday.toISOString()],
      );
      walletVentes = Number(walletVentesRow?.total || 0);

      const [walletDepRow] = await this.dataSource.query(
        `SELECT COALESCE(SUM(amount),0) as total FROM wallet_transactions
         WHERE user_id = $1 AND type = 'debit' AND created_at >= $2 AND created_at <= $3`,
        [userId, monday.toISOString(), sunday.toISOString()],
      );
      walletDepenses = Number(walletDepRow?.total || 0);

      const [walletPrevRow] = await this.dataSource.query(
        `SELECT COALESCE(SUM(amount),0) as total FROM wallet_transactions
         WHERE user_id = $1 AND type = 'credit' AND created_at >= $2 AND created_at <= $3`,
        [userId, prevMonday.toISOString(), prevSunday.toISOString()],
      );
      walletVentesPrev = Number(walletPrevRow?.total || 0);
    } catch (e: any) {
      this.logger.error(`[RAPPORT] wallet queries: ${e.message}`);
    }

    // ── Données caisse (marchands uniquement) ─────────────────────
    let caisseVentes = 0;
    let caisseDepenses = 0;
    let caisseVentesPrev = 0;
    let ventesParJour: Record<string, number> = {};
    let objectifs: any[] = [];
    let objectifsAtteints = 0;

    if (role === 'marchand') {
      try {
        const txCurrent = await this.dataSource.query(
          `SELECT type, montant, DATE(created_at) as jour FROM caisse_transactions
           WHERE user_id = $1 AND created_at >= $2 AND created_at <= $3`,
          [userId, monday.toISOString(), sunday.toISOString()],
        );

        const txPrev = await this.dataSource.query(
          `SELECT type, montant FROM caisse_transactions
           WHERE user_id = $1 AND created_at >= $2 AND created_at <= $3`,
          [userId, prevMonday.toISOString(), prevSunday.toISOString()],
        );

        caisseVentes = txCurrent
          .filter((t: any) => t.type === 'vente')
          .reduce((s: number, t: any) => s + Number(t.montant), 0);
        caisseDepenses = txCurrent
          .filter((t: any) => t.type === 'depense')
          .reduce((s: number, t: any) => s + Number(t.montant), 0);
        caisseVentesPrev = txPrev
          .filter((t: any) => t.type === 'vente')
          .reduce((s: number, t: any) => s + Number(t.montant), 0);

        // Ventes par jour
        txCurrent
          .filter((t: any) => t.type === 'vente')
          .forEach((t: any) => {
            const jour = t.jour instanceof Date
              ? t.jour.toISOString().split('T')[0]
              : String(t.jour).split('T')[0];
            ventesParJour[jour] = (ventesParJour[jour] || 0) + Number(t.montant);
          });

        // Objectifs
        try {
          objectifs = await this.dataSource.query(
            `SELECT objectif, date FROM objectifs_journaliers
             WHERE "userId" = $1 AND date >= $2 AND date <= $3`,
            [userId, monday.toISOString().split('T')[0], sunday.toISOString().split('T')[0]],
          );
        } catch {
          objectifs = [];
        }

        objectifsAtteints = objectifs.filter((o: any) => {
          const venteJour = ventesParJour[o.date] || 0;
          return venteJour >= Number(o.objectif) && Number(o.objectif) > 0;
        }).length;
      } catch (e: any) {
        this.logger.error(`[RAPPORT] caisse queries: ${e.message}`);
      }
    }

    // ── Synthèse ─────────────────────────────────────────────────
    // Pour les marchands : données caisse (ventes réelles).
    // Pour les autres rôles : données wallet (recharges/retraits).
    const totalVentes = role === 'marchand' ? caisseVentes : walletVentes;
    const totalDepenses = role === 'marchand' ? caisseDepenses : walletDepenses;
    const ventesPrev = role === 'marchand' ? caisseVentesPrev : walletVentesPrev;

    // Meilleur jour (caisse pour marchand, wallet pour les autres)
    let meilleurJour: { date: string; montant: number; nom: string } | null = null;
    if (role === 'marchand') {
      const entries = Object.entries(ventesParJour).sort((a, b) => b[1] - a[1]);
      if (entries.length > 0 && entries[0][1] > 0) {
        const dateStr = entries[0][0];
        meilleurJour = {
          date: dateStr,
          montant: entries[0][1],
          nom: JOURS_FR[new Date(dateStr).getDay()],
        };
      }
    } else {
      // Pour les wallets, on n'a pas le détail par jour ici → omis
    }

    const evolution = ventesPrev > 0
      ? Math.round(((totalVentes - ventesPrev) / ventesPrev) * 100)
      : 0;

    // ── Texte du rapport vocal ───────────────────────────────────
    const prenom = user?.firstName || 'Ma chère';
    const rapportVocal = totalVentes > 0
      ? `Bonjour ${prenom} ! Cette semaine tu as fait ${totalVentes.toLocaleString('fr-FR')} francs CFA de ventes. `
        + `${evolution >= 0 ? `C'est ${evolution}% de plus` : `C'est ${Math.abs(evolution)}% de moins`} que la semaine dernière. `
        + (meilleurJour ? `Ton meilleur jour c'était le ${meilleurJour.nom} avec ${meilleurJour.montant.toLocaleString('fr-FR')} francs CFA. ` : '')
        + (objectifsAtteints > 0 ? `Tu as atteint ${objectifsAtteints} objectif(s) cette semaine. ` : '')
        + `Continue comme ça !`
      : `Bonjour ${prenom} ! Pas encore de ventes enregistrées cette semaine. Ouvre ta journée et commence à vendre !`;

    // ── TTS ElevenLabs ───────────────────────────────────────────
    let audioBase64 = '';
    try {
      const apiKey = this.config.get('ELEVENLABS_API_KEY');
      const voiceId = this.config.get('ELEVENLABS_VOICE_ID') || 'Z6q6fRauBHtc4E9CUCbD';
      if (apiKey) {
        const res = await fetch(`https://api.elevenlabs.io/v1/text-to-speech/${voiceId}`, {
          method: 'POST',
          headers: { 'xi-api-key': apiKey, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            text: rapportVocal,
            model_id: 'eleven_multilingual_v2',
            voice_settings: { stability: 0.5, similarity_boost: 0.75 },
          }),
        });
        if (res.ok) {
          audioBase64 = Buffer.from(await res.arrayBuffer()).toString('base64');
        }
      }
    } catch (error) {
      this.logger.error('rapport TTS generation failed', error instanceof Error ? error.stack : String(error));
    }

    return {
      semaine: { debut: monday.toISOString().split('T')[0], fin: sunday.toISOString().split('T')[0] },
      totalVentes,
      totalDepenses,
      evolution,
      meilleurJour,
      ventesParJour,
      objectifsAtteints,
      totalObjectifs: objectifs.length,
      rapportVocal,
      audioBase64,
      // Données détaillées pour le frontend
      ...(role === 'marchand' ? {
        ventes: caisseVentes,
        depenses: caisseDepenses,
        ventesSemainePrecedente: caisseVentesPrev,
      } : {
        ventes: walletVentes,
        depenses: walletDepenses,
        ventesSemainePrecedente: walletVentesPrev,
        objectifsAtteints: 0,
        totalObjectifs: 0,
      }),
    };
  }
}
