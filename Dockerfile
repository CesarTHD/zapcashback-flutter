# Build do Flutter Web (mesma versão usada no desenvolvimento: 3.24.3).
FROM ghcr.io/cirruslabs/flutter:3.24.3 AS build

# No Railway, variáveis do serviço com o mesmo nome ficam disponíveis como build args.
ARG SUPABASE_URL
ARG SUPABASE_ANON_KEY
ARG SAT_API_URL

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get
COPY . .
RUN test -n "$SUPABASE_URL" && test -n "$SUPABASE_ANON_KEY" && test -n "$SAT_API_URL" \
 || (echo "Defina SUPABASE_URL, SUPABASE_ANON_KEY e SAT_API_URL" && exit 1)
RUN flutter build web --release \
    --dart-define=SUPABASE_URL="$SUPABASE_URL" \
    --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
    --dart-define=SAT_API_URL="$SAT_API_URL"

# Servidor estático; a imagem do nginx aplica envsubst nos templates (porta do Railway em $PORT).
FROM nginx:1.27-alpine
ENV PORT=8080
COPY deploy/nginx.conf.template /etc/nginx/templates/default.conf.template
COPY --from=build /app/build/web /usr/share/nginx/html
EXPOSE 8080
