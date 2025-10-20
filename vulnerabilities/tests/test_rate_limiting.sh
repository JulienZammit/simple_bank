#!/bin/bash
# Test: Missing Rate Limiting

BASE_URL="http://localhost:8080"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "🔴 Test Missing Rate Limiting - Bruteforce Sans Limite"
echo "========================================================"

TS=$(date +%s)
TARGET_USER="alice${TS}"

# 1. Créer un utilisateur cible
echo -n "1. Création utilisateur cible ($TARGET_USER)... "
curl -s -X POST "$BASE_URL/users" -H "Content-Type: application/json" \
  -d "{\"username\":\"$TARGET_USER\",\"password\":\"MySecretPass123!\",\"fullname\":\"Alice Target\",\"email\":\"${TARGET_USER}@test.com\"}" > /dev/null
echo -e "${GREEN}✓${NC}"

echo ""
echo -e "${RED}🚨 Exploitation de la vulnérabilité:${NC}"
echo ""
echo "2. Attaque par bruteforce (tentatives multiples sans limite):"
echo ""

# Tester 20 tentatives de login avec mauvais passwords
ATTEMPTS=20
SUCCESS_COUNT=0
START_TIME=$(date +%s)

echo "   Tentatives de login avec passwords incorrects:"
for i in $(seq 1 $ATTEMPTS); do
  PASSWORD="wrongpass${i}"
  
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$BASE_URL/users/login" \
    -H "Content-Type: application/json" \
    -d "{\"username\":\"$TARGET_USER\",\"password\":\"$PASSWORD\"}")
  
  if [ $((i % 5)) -eq 0 ]; then
    echo -n "   #$i... "
    if [ "$HTTP_CODE" = "401" ] || [ "$HTTP_CODE" = "404" ]; then
      echo -e "${YELLOW}Autorisé (HTTP $HTTP_CODE)${NC}"
      SUCCESS_COUNT=$((SUCCESS_COUNT + 1))
    else
      echo -e "${RED}Bloqué (HTTP $HTTP_CODE)${NC}"
    fi
  fi
done

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

echo ""
echo "═══════════════════════════════════════════════════"
echo ""

if [ $SUCCESS_COUNT -ge 3 ]; then
  echo -e "${RED}🔴 VULNÉRABILITÉ CONFIRMÉE!${NC}"
  echo ""
  echo "   Statistiques de l'attaque:"
  echo "   • Tentatives totales: $ATTEMPTS"
  echo "   • Tentatives acceptées: $SUCCESS_COUNT (aucune limite!)"
  echo "   • Durée: ${DURATION}s"
  echo "   • Vitesse: $((ATTEMPTS / DURATION)) req/sec"
  echo ""
  echo -e "${RED}   → Aucune limitation sur les tentatives de login!${NC}"
  echo -e "${RED}   → Un attaquant peut tester des milliers de passwords${NC}"
else
  echo -e "${GREEN}✓ Système protégé${NC}"
  echo "   → Rate limiting détecté après $SUCCESS_COUNT tentatives"
fi

echo ""
echo -e "${YELLOW}📋 Vulnérabilité détectée:${NC}"
echo "   Fichier: user_controller.go:148-153"
echo "   Problème: Aucune limitation sur tentatives de login"
echo ""
echo -e "${RED}🔴 Impact:${NC}"
echo "   • Bruteforce illimité de passwords"
echo "   • Compromission de comptes bancaires"
echo "   • Attaque par déni de service (saturation)"
echo "   • Non-conformité PSD2 (authentification forte requise)"
echo "   • Violation RGPD (protection données insuffisante)"
echo ""
echo -e "${YELLOW}💡 Scénario d'attaque réel:${NC}"
echo "   1. Attaquant utilise liste de passwords communs"
echo "      (rockyou.txt = 14 millions de passwords)"
echo "   2. Sans rate limiting: 100 req/sec possible"
echo "   3. Test de 1000 passwords = 10 secondes"
echo "   4. Test de 100K passwords = 17 minutes"
echo "   5. Avec botnet (1000 IPs): 100K req/sec"
echo "   6. → Compromission garantie des passwords faibles"
echo ""
echo -e "${YELLOW}💡 Attaque distribuée (DDoS + Bruteforce):${NC}"
echo "   • 1000 IPs × 100 req/sec = 100K tentatives/sec"
echo "   • 14 millions passwords en 2 minutes"
echo "   • Saturation serveur + compromission comptes"
echo ""
echo -e "${YELLOW}🛡️  Corrections requises:${NC}"
echo "   1. Rate Limiting par IP:"
echo "      • Max 5 tentatives / minute / IP"
echo "      • Blocage 15 min après 5 échecs"
echo ""
echo "   2. Rate Limiting par Username:"
echo "      • Max 5 tentatives / 15 min / user"
echo "      • Blocage 1h après 10 échecs totaux"
echo ""
echo "   3. CAPTCHA:"
echo "      • Après 3 échecs consécutifs"
echo "      • reCAPTCHA v3 recommandé"
echo ""
echo "   4. Multi-Factor Authentication (MFA):"
echo "      • OTP par SMS/Email"
echo "      • Authentificateur TOTP (Google Auth)"
echo "      • Obligatoire pour comptes bancaires"
echo ""
echo "   5. Monitoring & Alertes:"
echo "      • Alert si >10 échecs en 1 minute"
echo "      • Alert si tentatives depuis IPs multiples"
echo "      • Blocage automatique IP suspectes"
echo ""
echo -e "${YELLOW}📊 Limites recommandées (banking):${NC}"
echo "   • PSD2: Max 5 tentatives, MFA obligatoire"
echo "   • OWASP: Max 5/min par IP, 3/min par user"
echo "   • PCI-DSS: Blocage après 6 tentatives"
echo ""
echo -e "${GREEN}✓ Test terminé${NC}"
