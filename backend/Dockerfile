# ═══════════════════════════════════════════════════════════════════════════════
# Stage 1: Piper — TTS neuronal local (souverain, gratuit)
# ═══════════════════════════════════════════════════════════════════════════════
# Voix par défaut : siwis-low (français générique, 40 Mo).
# Pour utiliser la voix Tata Nanti Lou fine-tunée (quand elle sera disponible) :
#   Option A — Remplacer l'ARG et builder :
#     docker build --build-arg VOICE_URL=https://.../tata-lou.onnx \
#                  --build-arg VOICE_JSON_URL=https://.../tata-lou.onnx.json .
#   Option B — Monter le .onnx par volume (sans rebuild) :
#     volumes:
#       - /chemin/tata-lou.onnx:/opt/piper/voice.onnx:ro
#       - /chemin/tata-lou.onnx.json:/opt/piper/voice.onnx.json:ro
FROM alpine:3.20 AS piper-download
# Défensif : si le téléchargement échoue, le binaire est absent dans l'image
# finale et le backend replie sur la voix navigateur — aucun crash.
RUN apk add --no-cache curl tar
ARG PIPER_VERSION=2023.11.14-2
ARG VOICE_URL=https://huggingface.co/rhasspy/piper-voices/resolve/main/fr/fr_FR/siwis/low/fr_FR-siwis-low.onnx
ARG VOICE_JSON_URL=https://huggingface.co/rhasspy/piper-voices/resolve/main/fr/fr_FR/siwis/low/fr_FR-siwis-low.onnx.json
RUN set -ex \
  && mkdir -p /opt/piper \
  && curl -fsSLo /tmp/piper.tar.gz \
       "https://github.com/rhasspy/piper/releases/download/${PIPER_VERSION}/piper_linux_x86_64.tar.gz" \
  && tar -xzf /tmp/piper.tar.gz -C /opt/piper/ \
  && rm -f /tmp/piper.tar.gz \
  && curl -fsSLo /opt/piper/voice.onnx "${VOICE_URL}" \
  && curl -fsSLo /opt/piper/voice.onnx.json "${VOICE_JSON_URL}" \
  && chmod +x /opt/piper/piper/piper \
  && echo "[piper] OK — $(/opt/piper/piper/piper --version 2>&1 | head -1)"

# ═══════════════════════════════════════════════════════════════════════════════
# Stage 2: builder — compilation NestJS
# ═══════════════════════════════════════════════════════════════════════════════
FROM node:22-alpine AS builder
WORKDIR /app
RUN apk add --no-cache python3 make g++
COPY package.json package-lock.json ./
RUN npm ci
COPY tsconfig.json nest-cli.json ./
COPY src ./src
RUN ./node_modules/.bin/nest build

# ═══════════════════════════════════════════════════════════════════════════════
# Stage 3: runtime — image de production
# ═══════════════════════════════════════════════════════════════════════════════
FROM node:22-alpine
WORKDIR /app

ENV NODE_ENV=production
# Piper TTS — variables pour le moteur vocal local
ENV PIPER_BIN=/opt/piper/piper/piper
ENV PIPER_VOICE=/opt/piper/voice.onnx
ENV VOICE_LOCAL_TTS=1
ENV TTS_ENABLE_CLOUD=false
# Pas de ELEVENLABS_API_KEY ni ELEVENLABS_VOICE_ID — aucune dépendance cloud

RUN apk upgrade --no-cache libjxl && apk add --no-cache ffmpeg

# Piper binaire + modèle de voix + fichier de configuration .onnx.json
COPY --from=piper-download /opt/piper /opt/piper

COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx

COPY --from=builder /app/dist ./dist

EXPOSE 3000

# Health check intégré (utilisé par Docker, Render, Azure)
HEALTHCHECK --interval=30s --timeout=10s --retries=3 \
  CMD node -e "require('http').get('http://localhost:3000/api/v1/health', r => process.exit(r.statusCode === 200 ? 0 : 1))"

CMD ["node", "dist/main"]
