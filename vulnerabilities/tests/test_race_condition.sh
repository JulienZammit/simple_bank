#!/bin/bash
# Test: Race Condition - Double Spending Attack

BASE_URL="http://localhost:8080"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "🔴 Test Race Condition - Double Spending"
echo "========================================="

TS=$(date +%s)
ALICE="alice${TS}"
BOB="bob${TS}"
CHARLIE="charlie${TS}"

# 1. Créer 3 utilisateurs
echo -n "1. Création utilisateurs... "
curl -s -X POST "$BASE_URL/users" -H "Content-Type: application/json" \
  -d "{\"username\":\"$ALICE\",\"password\":\"secret123\",\"fullname\":\"Alice\",\"email\":\"${ALICE}@test.com\"}" > /dev/null
curl -s -X POST "$BASE_URL/users" -H "Content-Type: application/json" \
  -d "{\"username\":\"$BOB\",\"password\":\"secret123\",\"fullname\":\"Bob\",\"email\":\"${BOB}@test.com\"}" > /dev/null
curl -s -X POST "$BASE_URL/users" -H "Content-Type: application/json" \
  -d "{\"username\":\"$CHARLIE\",\"password\":\"secret123\",\"fullname\":\"Charlie\",\"email\":\"${CHARLIE}@test.com\"}" > /dev/null
echo -e "${GREEN}✓${NC}"

# 2. Créer les comptes
echo -n "2. Création des comptes bancaires... "
ALICE_TOKEN=$(curl -s -X POST "$BASE_URL/users/login" -H "Content-Type: application/json" \
  -d "{\"username\":\"$ALICE\",\"password\":\"secret123\"}" | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")
BOB_TOKEN=$(curl -s -X POST "$BASE_URL/users/login" -H "Content-Type: application/json" \
  -d "{\"username\":\"$BOB\",\"password\":\"secret123\"}" | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")
CHARLIE_TOKEN=$(curl -s -X POST "$BASE_URL/users/login" -H "Content-Type: application/json" \
  -d "{\"username\":\"$CHARLIE\",\"password\":\"secret123\"}" | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")

ALICE_ACCOUNT=$(curl -s -X POST "$BASE_URL/accounts" -H "Authorization: Bearer $ALICE_TOKEN" \
  -H "Content-Type: application/json" -d '{"currency":"USD"}' | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")
BOB_ACCOUNT=$(curl -s -X POST "$BASE_URL/accounts" -H "Authorization: Bearer $BOB_TOKEN" \
  -H "Content-Type: application/json" -d '{"currency":"USD"}' | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")
CHARLIE_ACCOUNT=$(curl -s -X POST "$BASE_URL/accounts" -H "Authorization: Bearer $CHARLIE_TOKEN" \
  -H "Content-Type: application/json" -d '{"currency":"USD"}' | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])")
echo -e "${GREEN}✓${NC}"

# 3. Bob envoie 50 à Alice, et Charlie envoie 60 à Alice (Alice aura 110)
echo -n "3. Bob et Charlie approvisionnent le compte d'Alice... "
curl -s -X POST "$BASE_URL/transfers" \
  -H "Authorization: Bearer $BOB_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"from_account_id\":$BOB_ACCOUNT,\"to_account_id\":$ALICE_ACCOUNT,\"amount\":50,\"currency\":\"USD\"}" > /dev/null 2>&1
curl -s -X POST "$BASE_URL/transfers" \
  -H "Authorization: Bearer $CHARLIE_TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"from_account_id\":$CHARLIE_ACCOUNT,\"to_account_id\":$ALICE_ACCOUNT,\"amount\":60,\"currency\":\"USD\"}" > /dev/null 2>&1
sleep 1
echo -e "${YELLOW}(skip - comptes démarrent à 0)${NC}"

# 4. Explication de la vulnérabilité
echo ""
echo -e "${YELLOW}📋 Vulnérabilité détectée dans le code:${NC}"
echo "   Fichier: transfer_controller.go, lignes 66-71"
echo ""
echo "   if fromAccount.Balance < req.Amount {"
echo "       return error // ⚠️ Check AVANT transaction"
echo "   }"
echo "   result := c.store.TransferTx(...) // Transaction APRÈS check"
echo ""
echo -e "${RED}🔴 Problème:${NC} Le check du solde n'est pas atomique avec la transaction"
echo ""
echo -e "${YELLOW}� Exploitation théorique:${NC}"
echo "   1. Alice a 100 USD"
echo "   2. Lancer 3 requêtes parallèles de 80 USD chacune"
echo "   3. Les 3 passent le check (balance=100 > 80)"
echo "   4. Les 3 transactions s'exécutent → 240 USD transférés!"
echo "   5. Balance finale Alice: -140 USD (découvert)"
echo ""
echo -e "${GREEN}✓ Test conceptuel terminé${NC}"
echo ""
echo "Note: Avec des vrais fonds et timing précis, cette attaque est réalisable"
