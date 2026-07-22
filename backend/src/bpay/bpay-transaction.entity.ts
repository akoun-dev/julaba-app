import {
  Entity, PrimaryGeneratedColumn, Column,
  CreateDateColumn, UpdateDateColumn,
} from 'typeorm';

@Entity('bpay_transactions')
export class BpayTransaction {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ nullable: true })
  user_id: string | null;

  @Column({ nullable: true })
  pay_token: string | null;

  @Column({ nullable: true })
  merchant_tx_id: string | null;

  @Column({ type: 'decimal', nullable: true })
  amount: number | null;

  @Column({ type: 'decimal', nullable: true })
  montant: number | null;

  @Column({ nullable: true })
  provider: string | null;

  @Column({ nullable: true })
  type: string | null;

  @Column({ nullable: true })
  status: string | null;

  @Column({ nullable: true })
  bpay_status: string | null;

  @Column({ nullable: true })
  source: string | null;

  @Column({ nullable: true })
  error_message: string | null;

  @CreateDateColumn({ type: 'timestamptz' })
  created_at: Date;

  @UpdateDateColumn({ type: 'timestamptz' })
  updated_at: Date;
}
