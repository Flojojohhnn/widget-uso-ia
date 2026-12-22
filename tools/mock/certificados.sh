#!/usr/bin/env bash
# Certificados descartables para el servidor de prueba.
set -e
export MSYS_NO_PATHCONV=1
openssl req -x509 -newkey rsa:2048 -nodes -keyout ca.key -out ca.crt -days 3 -subj "/CN=prueba-uso-ia" 2>/dev/null
openssl req -newkey rsa:2048 -nodes -keyout s.key -out s.csr -subj "/CN=api.anthropic.com" 2>/dev/null
printf "subjectAltName=DNS:api.anthropic.com,DNS:platform.claude.com,DNS:claude.ai,DNS:*.anthropic.com,DNS:*.claude.com" > ext
openssl x509 -req -in s.csr -CA ca.crt -CAkey ca.key -CAcreateserial -out s.crt -days 3 -extfile ext 2>/dev/null
