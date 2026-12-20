FROM nginx:stable-alpine

COPY nginx.conf /etc/nginx/nginx.conf
COPY exports/web/ /usr/share/nginx/html/

RUN test -s /usr/share/nginx/html/index.html \
    && test -s /usr/share/nginx/html/index.js \
    && test -s /usr/share/nginx/html/index.wasm \
    && test -s /usr/share/nginx/html/index.pck

USER nginx
EXPOSE 8060

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD wget -q --spider http://127.0.0.1:8060/ || exit 1

ENTRYPOINT ["nginx"]
CMD ["-g", "daemon off;"]
