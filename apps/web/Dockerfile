FROM ghcr.io/cirruslabs/flutter:stable AS build
WORKDIR /app
COPY apps/mobile/pubspec.yaml apps/mobile/pubspec.lock* ./
RUN flutter pub get
COPY apps/mobile/ ./
RUN flutter build web --release

FROM nginx:1.27-alpine
COPY apps/web/nginx.conf.template /etc/nginx/templates/default.conf.template
COPY --from=build /app/build/web /usr/share/nginx/html
EXPOSE 8080
CMD ["sh", "-c", "envsubst '\u0024{API_UPSTREAM}' < /etc/nginx/templates/default.conf.template > /etc/nginx/conf.d/default.conf && nginx -g 'daemon off;'"]
