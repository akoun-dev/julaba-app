import {
  Entity, PrimaryGeneratedColumn, Column,
  CreateDateColumn, UpdateDateColumn, Index,
} from 'typeorm';

@Entity('produits')
@Index('idx_produits_marchand', ['marchand_id'])
export class Produit {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column()
  marchand_id: string;

  @Column()
  nom: string;

  @Column({ type: 'decimal', default: 0 })
  prix: number;

  @Column({ type: 'decimal', default: 0 })
  prix_achat: number;

  @Column({ nullable: true })
  categorie: string | null;

  @Column({ type: 'decimal', default: 0 })
  stock: number;

  @Column({ nullable: true })
  unite: string | null;

  @Column({ nullable: true })
  image: string | null;

  @Column({ default: true })
  actif: boolean;

  @Column({ type: 'decimal', nullable: true })
  seuil_alerte: number | null;

  @Column({ type: 'date', nullable: true })
  date_peremption: string | null;

  @CreateDateColumn({ type: 'timestamptz' })
  created_at: Date;

  @UpdateDateColumn({ type: 'timestamptz' })
  updated_at: Date;
}
