# syntax=docker/dockerfile:1

# Placeholder image: serves a static page so a newly created repository can be
# deployed and verified end to end before any application code exists. Replace
# this with the real build, and adjust the ports in deploy/ to match.
FROM nginx:alpine
COPY index.html /usr/share/nginx/html/index.html
EXPOSE 80
