import {
  Entity, PrimaryGeneratedColumn, Column,
  CreateDateColumn, UpdateDateColumn, Index, Unique,
} from 'typeorm';

@Entity('caisse_sessions')
@Unique('ux_caisse_sessions_marchand_date', ['marchand_id', 'date'])
export class CaisseSession {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column()
  marchand_id: string;

  @Column({ type: 'date' })
  date: string;

  @Column({ type: 'decimal', default: 0 })
  fond_initial: number;

  @Column({ type: 'decimal', default: 0 })
  fond_final: number;

  @Column({ default: true })
  ouvert: boolean;

  @Column({ type: 'timestamptz', nullable: true })
  heure_ouverture: Date | null;

  @Column({ type: 'timestamptz', nullable: true })
  heure_fermeture: Date | null;

  @Column({ nullable: true })
  notes: string | null;

  @CreateDateColumn({ type: 'timestamptz' })
  created_at: Date;

  @UpdateDateColumn({ type: 'timestamptz' })
  updated_at: Date;
}
