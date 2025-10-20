#!/bin/bash
# Test: Information Disclosure - Username Enumeration

BASE_URL="http://localhost:8080"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "🔴 Test Information Disclosure - Énumération Usernames"
echo "======================================================="

TS=$(date +%s)
EXISTING_USER="alice${TS}"
FAKE_USER="nonexistent${TS}"

# 1. Créer un utilisateur connu
echo -n "1. Création utilisateur existant ($EXISTING_USER)... "
curl -s -X POST "$BASE_URL/users" -H "Content-Type: application/json" \
  -d "{\"username\":\"$EXISTING_USER\",\"password\":\"secret123\",\"fullname\":\"Alice\",\"email\":\"${EXISTING_USER}@test.com\"}" > /dev/null
echo -e "${GREEN}✓${NC}"

echo ""
echo -e "${RED}🚨 Exploitation de la vulnérabilité:${NC}"

# 2. Test avec username inexistant
echo ""
echo "2. Tentative de login avec username INEXISTANT:"
echo "   Username: $FAKE_USER"
echo "   Password: wrongpass"
echo ""

RESULT_FAKE=$(curl -s -X POST "$BASE_URL/users/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$FAKE_USER\",\"password\":\"wrongpass\"}")

STATUS_FAKE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$BASE_URL/users/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$FAKE_USER\",\"password\":\"wrongpass\"}")

echo "   HTTP Status: $STATUS_FAKE"
ERROR_FAKE=$(echo "$RESULT_FAKE" | python3 -c "import sys,json; print(json.load(sys.stdin).get('error',''))" 2>/dev/null || echo "N/A")
echo "   Error: $ERROR_FAKE"

# 3. Test avec username existant mais mauvais password
echo ""
echo "3. Tentative de login avec username EXISTANT:"
echo "   Username: $EXISTING_USER"
echo "   Password: wrongpass"
echo ""

RESULT_EXIST=$(curl -s -X POST "$BASE_URL/users/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$EXISTING_USER\",\"password\":\"wrongpass\"}")

STATUS_EXIST=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$BASE_URL/users/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$EXISTING_USER\",\"password\":\"wrongpass\"}")

echo "   HTTP Status: $STATUS_EXIST"
ERROR_EXIST=$(echo "$RESULT_EXIST" | python3 -c "import sys,json; print(json.load(sys.stdin).get('error',''))" 2>/dev/null || echo "N/A")
echo "   Error: $ERROR_EXIST"

# 4. Analyse de la vulnérabilité
echo ""
echo "═══════════════════════════════════════════════════"
echo ""

if [ "$STATUS_FAKE" != "$STATUS_EXIST" ]; then
  echo -e "${RED}🔴 VULNÉRABILITÉ CONFIRMÉE!${NC}"
  echo ""
  echo "   Codes HTTP différents:"
  echo "   • Username inexistant: HTTP $STATUS_FAKE"
  echo "   • Username existant:   HTTP $STATUS_EXIST"
  echo ""
  echo "   Messages différents:"
  echo "   • Username inexistant: '$ERROR_FAKE'"
  echo "   • Username existant:   '$ERROR_EXIST'"
  echo ""
  echo -e "${RED}   → Un attaquant peut énumérer les usernames valides!${NC}"
elif [[ "$ERROR_FAKE" == *"not found"* ]] && [[ "$ERROR_EXIST" == *"password"* ]]; then
  echo -e "${RED}🔴 VULNÉRABILITÉ CONFIRMÉE!${NC}"
  echo ""
  echo "   Messages révélateurs:"
  echo "   • Username inexistant: '$ERROR_FAKE'"
  echo "   • Username existant:   '$ERROR_EXIST'"
  echo ""
  echo -e "${RED}   → Un attaquant peut énumérer les usernames valides!${NC}"
else
  echo -e "${GREEN}✓ Système sécurisé${NC}"
  echo "   → Messages et codes identiques"
fi

echo ""
echo -e "${YELLOW}📋 Vulnérabilité détectée:${NC}"
echo "   Fichier: user_controller.go:135-151"
echo "   Problème: Messages d'erreur différents révèlent existence des users"
echo ""
echo -e "${RED}🔴 Impact:${NC}"
echo "   • Énumération de tous les comptes bancaires"
echo "   • Liste de cibles pour bruteforce"
echo "   • Facilite phishing et social engineering"
echo "   • Violation de confidentialité"
echo ""
echo -e "${YELLOW}💡 Scénario d'attaque:${NC}"
echo "   1. Attaquant teste des usernames communs"
echo "   2. Collecte la liste des usernames valides"
echo "   3. Lance attaque par dictionnaire ciblée"
echo "   4. Ou utilise pour phishing personnalisé"
echo ""
echo -e "${YELLOW}🛡️  Correction:${NC}"
echo "   Retourner toujours: 'Invalid username or password'"
echo "   Avec le même code HTTP (401) dans tous les cas"
echo ""
echo -e "${GREEN}✓ Test terminé${NC}"
