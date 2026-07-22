#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════════════════
# fine-tune-piper-voice.sh — Fine-tuning d'une voix Piper (Tata Nanti Lou)
# ═══════════════════════════════════════════════════════════════════════════════
# Usage :
#   ./finetune-piper-voice.sh --dataset /chemin/dataset --name tata-lou
#
# Le dossier dataset doit contenir :
#   metadata.csv   (format ljspeech : id|texte)
#   wav/           (fichiers WAV 22 kHz mono 16 bits)
#
# Sortie dans /output/<name>/ :
#   <name>.onnx        — modèle de voix à embarquer dans le Dockerfile
#   <name>.onnx.json   — configuration associée
#
# Prérequis :
#   - Docker installé avec support GPU (nvidia-docker)
#   - GPU NVIDIA (8 Go VRAM minimum, 24 Go recommandé)
#   - 20 Go d'espace disque libre
# ═══════════════════════════════════════════════════════════════════════════════
set -euo pipefail

# ── Couleurs ─────────────────────────────────────────────────────────────────
ROUGE='\033[0;31m'
VERT='\033[0;32m'
JAUNE='\033[1;33m'
BLEU='\033[0;34m'
NC='\033[0m' # Pas de couleur

info()  { echo -e "${BLEU}[INFO]${NC}  $*"; }
ok()    { echo -e "${VERT}[OK]${NC}    $*"; }
warn()  { echo -e "${JAUNE}[WARN]${NC}  $*"; }
err()   { echo -e "${ROUGE}[ERR]${NC}   $*"; }
die()   { err "$*"; exit 1; }

# ── Valeurs par défaut ───────────────────────────────────────────────────────
DATASET=""
NAME="tata-lou"
OUTPUT_DIR="$(cd "$(dirname "$0")/.." && pwd)/.piper-models"
QUALITY="medium"
BATCH_SIZE="12"
MAX_EPOCHS="1000"
PIPER_DIR=""
SKIP_BUILD=false
DRY_RUN=false

# ── Parse des arguments ──────────────────────────────────────────────────────
usage() {
  echo "Usage: $0 --dataset <path> [options]"
  echo ""
  echo "Options obligatoires :"
  echo "  --dataset <path>     Dossier contenant metadata.csv + wav/"
  echo ""
  echo "Options facultatives :"
  echo "  --name <str>         Nom du modèle (défaut: tata-lou)"
  echo "  --quality <str>      Qualité : low | medium | high (défaut: medium)"
  echo "  --batch-size <int>   Batch size selon VRAM (défaut: 12)"
  echo "  --max-epochs <int>   Nombre d'epochs max (défaut: 1000)"
  echo "  --output <path>      Dossier de sortie (défaut: <projet>/.piper-models)"
  echo "  --piper-dir <path>   Chemin vers le dépôt Piper cloné (optionnel)"
  echo "  --skip-build         Ne pas rebuild l'image Docker d'entraînement"
  echo "  --dry-run            Afficher les commandes sans les exécuter"
  echo ""
  echo "Exemple :"
  echo "  $0 --dataset ~/datasets/tata-lou --name tata-lou --quality high"
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dataset)    DATASET="$2";     shift 2 ;;
    --name)       NAME="$2";        shift 2 ;;
    --quality)    QUALITY="$2";     shift 2 ;;
    --batch-size) BATCH_SIZE="$2";  shift 2 ;;
    --max-epochs) MAX_EPOCHS="$2";  shift 2 ;;
    --output)     OUTPUT_DIR="$2";  shift 2 ;;
    --piper-dir)  PIPER_DIR="$2";   shift 2 ;;
    --skip-build) SKIP_BUILD=true;  shift   ;;
    --dry-run)    DRY_RUN=true;     shift   ;;
    -h|--help)    usage                    ;;
    *)            echo "Option inconnue: $1"; usage ;;
  esac
done

# ── Vérifications préalables ─────────────────────────────────────────────────
echo ""
echo "╔══════════════════════════════════════════════════════════════════╗"
echo "║     Fine-tuning Piper — Voix \"${NAME}\"                     ║"
echo "╚══════════════════════════════════════════════════════════════════╝"
echo ""

# Dataset
[[ -z "$DATASET" ]] && die "Argument --dataset obligatoire"
[[ ! -d "$DATASET" ]] && die "Le dossier dataset '$DATASET' n'existe pas"
[[ ! -f "$DATASET/metadata.csv" ]] && die "$DATASET/metadata.csv introuvable"
[[ ! -d "$DATASET/wav" ]] && die "$DATASET/wav/ introuvable"

NB_AUDIOS=$(find "$DATASET/wav" -name '*.wav' 2>/dev/null | wc -l)
NB_LIGNES=$(wc -l < "$DATASET/metadata.csv")
info "Dataset : $NB_LIGNES lignes dans metadata.csv, $NB_AUDIOS fichiers WAV"
[[ "$NB_AUDIOS" -lt 50 ]] && warn "Moins de 50 audios — la qualité sera limitée"
[[ "$NB_AUDIOS" -lt 10 ]] && die "Il faut au moins 10 enregistrements"

# Docker
command -v docker &>/dev/null || die "Docker n'est pas installé"
docker info &>/dev/null || die "Docker n'est pas lancé (sudo peut être nécessaire)"

# GPU
GPU_AVAILABLE=false
if docker info 2>/dev/null | grep -q 'nvidia'; then
  GPU_AVAILABLE=true
  info "GPU NVIDIA détecté"
else
  warn "GPU NVIDIA non détecté — l'entraînement sera TRÈS lent (CPU)"
  warn "Installez nvidia-docker : https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/"
  echo ""
  read -rp "Continuer sans GPU ? (o/N) " answer
  [[ "$answer" != "o" ]] && die "Annulé"
fi

# Espace disque
ESPACE=$(df --output=avail "$(dirname "$OUTPUT_DIR")" 2>/dev/null | tail -1)
[[ -z "$ESPACE" ]] && ESPACE=0
[[ "$ESPACE" -lt 20000000 ]] && warn "Espace disque faible (< 20 Go)"

mkdir -p "$OUTPUT_DIR"

# ── Fonctions utilitaires ────────────────────────────────────────────────────
run() {
  if [[ "$DRY_RUN" == true ]]; then
    echo -e "${JAUNE}[DRY-RUN]${NC} $*"
  else
    info "Exécution : $*"
    eval "$*"
  fi
}

# ── Étape 1 : Cloner / préparer Piper ─────────────────────────────────────────
echo ""
info "═══════════════════════════════════════════════════════"
info "ÉTAPE 1/7 — Préparation du dépôt Piper"
info "═══════════════════════════════════════════════════════"

if [[ -z "$PIPER_DIR" ]]; then
  PIPER_DIR="/tmp/piper-${NAME}"
  if [[ ! -d "$PIPER_DIR" ]]; then
    run "git clone --depth 1 https://github.com/rhasspy/piper.git \"$PIPER_DIR\""
  else
    ok "Dépôt Piper déjà présent dans $PIPER_DIR"
  fi
else
  [[ ! -d "$PIPER_DIR" ]] && die "Le dossier Piper '$PIPER_DIR' n'existe pas"
  ok "Utilisation du dépôt existant : $PIPER_DIR"
fi

# ── Étape 2 : Build de l'image Docker d'entraînement ──────────────────────────
echo ""
info "═══════════════════════════════════════════════════════"
info "ÉTAPE 2/7 — Build de l'image Docker d'entraînement"
info "═══════════════════════════════════════════════════════"

DOCKER_IMAGE="piper-train-${NAME}:latest"

if [[ "$SKIP_BUILD" == true ]]; then
  ok "Build ignoré (--skip-build)"
elif docker image inspect "$DOCKER_IMAGE" &>/dev/null; then
  ok "Image $DOCKER_IMAGE déjà présente"
  read -rp "Rebuild ? (o/N) " answer
  [[ "$answer" == "o" ]] && run "docker build -f \"$PIPER_DIR/Dockerfile.train\" -t \"$DOCKER_IMAGE\" \"$PIPER_DIR\""
else
  run "docker build -f \"$PIPER_DIR/Dockerfile.train\" -t \"$DOCKER_IMAGE\" \"$PIPER_DIR\""
fi

DOCKER_BASE="docker run --rm -it"
[[ "$GPU_AVAILABLE" == true ]] && DOCKER_BASE="$DOCKER_BASE --gpus all"

# ── Étape 3 : Pré-traitement (phonémisation) ──────────────────────────────────
echo ""
info "═══════════════════════════════════════════════════════"
info "ÉTAPE 3/7 — Pré-traitement du dataset (phonémisation)"
info "═══════════════════════════════════════════════════════"

TRAINING_DIR="/tmp/piper-training-${NAME}"
mkdir -p "$TRAINING_DIR"

run "${DOCKER_BASE} \\
  -v \"$DATASET\":/dataset:ro \\
  -v \"$TRAINING_DIR\":/training \\
  \"$DOCKER_IMAGE\" \\
  python3 -m piper_train.preprocess \\
    --language fr-fr \\
    --input-dir /dataset \\
    --output-dir /training \\
    --dataset-format ljspeech \\
    --single-speaker \\
    --sample-rate 22050"

[[ ! -f "$TRAINING_DIR/config.json" ]] && die "Pré-traitement échoué — config.json absent"
ok "Pré-traitement terminé"

# ── Étape 4 : Téléchargement du checkpoint de base ────────────────────────────
echo ""
info "═══════════════════════════════════════════════════════"
info "ÉTAPE 4/7 — Téléchargement du checkpoint pré-entraîné"
info "═══════════════════════════════════════════════════════"

CHECKPOINT_URL="https://huggingface.co/datasets/rhasspy/piper-checkpoints/resolve/main/fr/fr_FR/siwis/${QUALITY}/epoch.ckpt"
CHECKPOINT_DIR="$TRAINING_DIR/checkpoints"
mkdir -p "$CHECKPOINT_DIR"

if [[ -f "$CHECKPOINT_DIR/epoch.ckpt" ]]; then
  ok "Checkpoint déjà présent"
else
  info "Téléchargement du checkpoint siwis ($QUALITY)..."
  run "curl -fsSLo \"$CHECKPOINT_DIR/epoch.ckpt\" \"$CHECKPOINT_URL\""
  [[ ! -f "$CHECKPOINT_DIR/epoch.ckpt" ]] && die "Téléchargement du checkpoint échoué"
fi

# ── Étape 5 : Fine-tuning ─────────────────────────────────────────────────────
echo ""
info "═══════════════════════════════════════════════════════"
info "ÉTAPE 5/7 — Fine-tuning (qualité=$QUALITY, batch=$BATCH_SIZE, epochs=$MAX_EPOCHS)"
info "═══════════════════════════════════════════════════════"
info "Suivi TensorBoard : http://localhost:6006"
info "Appuyez sur Ctrl+C pour interrompre (le checkpoint sera sauvegardé)"
echo ""

run "${DOCKER_BASE} \\
  -p 6006:6006 \\
  -v \"$TRAINING_DIR\":/training \\
  -v \"$CHECKPOINT_DIR/epoch.ckpt\":/checkpoint.ckpt \\
  \"$DOCKER_IMAGE\" \\
  bash -c ' \\
    tensorboard --logdir /training --host 0.0.0.0 &>/dev/null & \\
    python3 -m piper_train \\
      --dataset-dir /training \\
      --accelerator gpu \\
      --devices 1 \\
      --batch-size $BATCH_SIZE \\
      --max_epochs $MAX_EPOCHS \\
      --resume_from_checkpoint /checkpoint.ckpt \\
      --validation_split 0.05 \\
      --test_split 0.05 \\
      --quality $QUALITY \\
      --precision 16 \\
  '"

# ── Étape 6 : Export ONNX ────────────────────────────────────────────────────
echo ""
info "═══════════════════════════════════════════════════════"
info "ÉTAPE 6/7 — Export du modèle ONNX"
info "═══════════════════════════════════════════════════════"

# Chercher le dernier checkpoint dans lightning_logs
CKPT_FILE=$(find "$TRAINING_DIR/lightning_logs" -name '*.ckpt' 2>/dev/null | sort | tail -1)
if [[ -z "$CKPT_FILE" ]]; then
  # Repli : chercher dans les sous-dossiers version_X
  CKPT_FILE=$(find "$TRAINING_DIR" -path '*/checkpoints/*.ckpt' 2>/dev/null | sort | tail -1)
fi

if [[ -z "$CKPT_FILE" ]]; then
  warn "Aucun checkpoint trouvé dans $TRAINING_DIR/lightning_logs/"
  warn "Veuillez spécifier manuellement le chemin du checkpoint"
  read -rp "Chemin du checkpoint .ckpt : " CKPT_FILE
  [[ -z "$CKPT_FILE" ]] && die "Aucun checkpoint fourni"
fi

# Convertir le chemin hôte en chemin conteneur (le volume monte TRAINING_DIR sur /training)
CKPT_REL="${CKPT_FILE#$TRAINING_DIR/}"
info "Checkpoint (hôte) : $CKPT_FILE"
info "Checkpoint (conteneur) : /training/$CKPT_REL"
run "mkdir -p \"$OUTPUT_DIR\""

run "${DOCKER_BASE} \\
  -v \"$TRAINING_DIR\":/training \\
  -v \"$OUTPUT_DIR\":/output \\
  \"$DOCKER_IMAGE\" \\
  python3 -m piper_train.export_onnx \\
    \"/training/$CKPT_REL\" \\
    \"/output/${NAME}.onnx\""

# Copier la config
if [[ -f "$TRAINING_DIR/config.json" ]]; then
  run "cp \"$TRAINING_DIR/config.json\" \"$OUTPUT_DIR/${NAME}.onnx.json\""
fi

# ── Étape 7 : Test du modèle ─────────────────────────────────────────────────
echo ""
info "═══════════════════════════════════════════════════════"
info "ÉTAPE 7/7 — Test du modèle produit"
info "═══════════════════════════════════════════════════════"

if [[ -f "$OUTPUT_DIR/${NAME}.onnx" ]]; then
  TAILLE=$(du -h "$OUTPUT_DIR/${NAME}.onnx" | cut -f1)
  ok "Modèle ONNX produit : $OUTPUT_DIR/${NAME}.onnx ($TAILLE)"
  ok "Configuration : $OUTPUT_DIR/${NAME}.onnx.json"

  # Test rapide si le binaire Piper est disponible
  if command -v piper &>/dev/null; then
    info "Test de synthèse vocale..."
    echo "Bonjour ma chère, comment ça va aujourd'hui ?" | \
      piper --model "$OUTPUT_DIR/${NAME}.onnx" --output_file /tmp/test-${NAME}.wav
    if [[ -f /tmp/test-${NAME}.wav ]]; then
      ok "Synthèse OK — /tmp/test-${NAME}.wav"
    fi
  else
    info "Binaire Piper non trouvé — test ignoré"
  fi
else
  warn "Le fichier .onnx n'a pas été trouvé dans $OUTPUT_DIR"
fi

# ── Résumé final ──────────────────────────────────────────────────────────────
echo ""
echo "╔══════════════════════════════════════════════════════════════════╗"
echo "║                     FINE-TUNING TERMINÉ                         ║"                        
echo "╚══════════════════════════════════════════════════════════════════╝"
echo ""
echo "  Modèle :     $OUTPUT_DIR/${NAME}.onnx"
echo "  Config :     $OUTPUT_DIR/${NAME}.onnx.json"
echo "  Qualité :    $QUALITY ($([[ -f "$OUTPUT_DIR/${NAME}.onnx" ]] && du -h "$OUTPUT_DIR/${NAME}.onnx" | cut -f1) | 0 Mo)"
echo ""
echo "  Pour intégrer dans Julaba :"
echo ""
echo "  Option A — Volume mount (rapide) :"
echo "    docker compose -f docker-compose.yml run --rm \\"
echo "      -v $OUTPUT_DIR/${NAME}.onnx:/opt/piper/voice.onnx:ro \\"
echo "      -v $OUTPUT_DIR/${NAME}.onnx.json:/opt/piper/voice.onnx.json:ro \\"
echo "      backend"
echo ""
echo "  Option B — Rebuild de l'image :"
echo "    docker build \\"
echo "      --build-arg VOICE_URL=file://$OUTPUT_DIR/${NAME}.onnx \\"
echo "      --build-arg VOICE_JSON_URL=file://$OUTPUT_DIR/${NAME}.onnx.json \\"
echo "      -f backend/Dockerfile -t julaba-backend:latest ."
echo ""
echo "  Tableau de bord TensorBoard :"
echo "    docker run --rm -p 6006:6006 -v $TRAINING_DIR:/training $DOCKER_IMAGE \\"
echo "      tensorboard --logdir /training --host 0.0.0.0"
echo ""
