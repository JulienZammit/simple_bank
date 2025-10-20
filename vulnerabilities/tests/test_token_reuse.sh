#!/bin/bash
# Test: Session Fixation - Token Not Revoked

BASE_URL="http://localhost:8080"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "🔴 Test Session Fixation - Token Non Révoqué"
echo "============================================="

TS=$(date +%s)
ALICE="alice${TS}"

# 1. Créer Alice
echo -n "1. Création utilisateur Alice... "
curl -s -X POST "$BASE_URL/users" -H "Content-Type: application/json" \
  -d "{\"username\":\"$ALICE\",\"password\":\"secret123\",\"fullname\":\"Alice\",\"email\":\"${ALICE}@test.com\"}" > /dev/null
echo -e "${GREEN}✓${NC}"

# 2. Alice se connecte
echo -n "2. Alice se connecte... "
ALICE_TOKEN=$(curl -s -X POST "$BASE_URL/users/login" -H "Content-Type: application/json" \
  -d "{\"username\":\"$ALICE\",\"password\":\"secret123\"}" | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")
echo -e "${GREEN}✓${NC}"
echo "   Token: ${ALICE_TOKEN:0:40}..."

# 3. Alice crée un compte (preuve que le token fonctionne)
echo -n "3. Alice crée un compte bancaire... "
ACCOUNT=$(curl -s -X POST "$BASE_URL/accounts" \
  -H "Authorization: Bearer $ALICE_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"currency":"USD"}')
if echo "$ACCOUNT" | grep -q '"id"'; then
  ACCOUNT_ID=$(echo "$ACCOUNT" | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")
  echo -e "${GREEN}✓ (ID: $ACCOUNT_ID)${NC}"
else
  echo -e "${RED}✗ Échec${NC}"
  exit 1
fi

# 4. Attaquant vole le token
echo ""
echo -e "${YELLOW}📱 Scénario: Un attaquant vole le token d'Alice${NC}"
echo "   (XSS, Man-in-the-Middle, malware, etc.)"
STOLEN_TOKEN="$ALICE_TOKEN"
echo "   Token volé: ${STOLEN_TOKEN:0:40}..."

# 5. Alice se déconnecte
echo ""
echo -n "4. Alice se déconnecte (logout)... "
LOGOUT_RESULT=$(curl -s -X POST "$BASE_URL/users/logout" \
  -H "Authorization: Bearer $ALICE_TOKEN")
if echo "$LOGOUT_RESULT" | grep -q "logged out"; then
  echo -e "${GREEN}✓${NC}"
else
  echo -e "${RED}✗ Échec logout${NC}"
fi

# 6. Attaquant utilise le token volé APRÈS le logout
echo ""
echo -e "${RED}🚨 Test de vulnérabilité:${NC}"
echo -n "5. Attaquant utilise le token APRÈS le logout d'Alice... "
ATTACK_RESULT=$(curl -s -X GET "$BASE_URL/accounts/$ACCOUNT_ID" \
  -H "Authorization: Bearer $STOLEN_TOKEN")

if echo "$ATTACK_RESULT" | grep -q '"owner"'; then
  echo -e "${RED}✗ VULNÉRABILITÉ CONFIRMÉE!${NC}"
  echo ""
  echo -e "${RED}   → Le token fonctionne TOUJOURS après logout${NC}"
  echo "   → L'attaquant peut accéder au compte d'Alice"
  echo "   → Données récupérées:"
  echo "$ATTACK_RESULT" | python3 -c "import sys,json; d=json.load(sys.stdin); print(f'     • Balance: {d[\"balance\"]} {d[\"currency\"]}'); print(f'     • Owner: {d[\"owner\"]}')"
else
  echo -e "${GREEN}✓ Token révoqué${NC}"
  echo "   → Le système a correctement invalidé le token"
fi

echo ""
echo -e "${YELLOW}📋 Vulnérabilité détectée:${NC}"
echo "   Fichier: auth_middleware.go (pas de vérification de révocation)"
echo "   Fichier: user_controller.go:168-174 (logout sans révocation)"
echo ""
echo -e "${RED}🔴 Impact:${NC}"
echo "   • Token volé utilisable jusqu'à expiration naturelle"
echo "   • Logout n'offre aucune protection"
echo "   • Non-conformité PSD2 (directive bancaire européenne)"
echo ""
echo -e "${GREEN}✓ Test terminé${NC}"
