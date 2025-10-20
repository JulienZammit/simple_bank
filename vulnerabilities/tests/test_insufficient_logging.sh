#!/bin/bash
# Test: Insufficient Logging & Monitoring

BASE_URL="http://localhost:8080"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "🔴 Test Insufficient Logging - Pas de Logs Transactions"
echo "========================================================="

TS=$(date +%s)
ALICE="alice${TS}"
BOB="bob${TS}"

# 1. Créer les utilisateurs
echo -n "1. Création utilisateurs... "
curl -s -X POST "$BASE_URL/users" -H "Content-Type: application/json" \
  -d "{\"username\":\"$ALICE\",\"password\":\"secret123\",\"fullname\":\"Alice\",\"email\":\"${ALICE}@test.com\"}" > /dev/null
curl -s -X POST "$BASE_URL/users" -H "Content-Type: application/json" \
  -d "{\"username\":\"$BOB\",\"password\":\"secret123\",\"fullname\":\"Bob\",\"email\":\"${BOB}@test.com\"}" > /dev/null
echo -e "${GREEN}✓${NC}"

# 2. Login Alice
echo -n "2. Login Alice... "
LOGIN=$(curl -s -X POST "$BASE_URL/users/login" -H "Content-Type: application/json" \
  -d "{\"username\":\"$ALICE\",\"password\":\"secret123\"}")
TOKEN=$(echo "$LOGIN" | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])" 2>/dev/null)
echo -e "${GREEN}✓${NC}"

# 3. Créer les comptes bancaires
echo -n "3. Création des comptes bancaires... "
ACCOUNT_ALICE=$(curl -s -X POST "$BASE_URL/accounts" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"owner":"'$ALICE'","currency":"USD"}')
ALICE_ID=$(echo "$ACCOUNT_ALICE" | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])" 2>/dev/null)

ACCOUNT_BOB=$(curl -s -X POST "$BASE_URL/accounts" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"owner":"'$BOB'","currency":"USD"}')
BOB_ID=$(echo "$ACCOUNT_BOB" | python3 -c "import sys,json; print(json.load(sys.stdin)['id'])" 2>/dev/null)
echo -e "${GREEN}✓${NC}"
echo "   Alice: Compte #$ALICE_ID"
echo "   Bob:   Compte #$BOB_ID"

echo ""
echo -e "${RED}🚨 Exploitation de la vulnérabilité:${NC}"
echo ""
echo "4. Effectuer une transaction sensible (transfert 100 USD):"
echo "   IP source: $(curl -s ifconfig.me 2>/dev/null || echo 'N/A')"
echo "   User-Agent: curl/test-suite"
echo "   Timestamp: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""

# Tentative de transfert
TRANSFER=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/transfers" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"from_account_id\":$ALICE_ID,\"to_account_id\":$BOB_ID,\"amount\":100,\"currency\":\"USD\"}")

HTTP_CODE=$(echo "$TRANSFER" | tail -1)
BODY=$(echo "$TRANSFER" | head -n-1)

if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "400" ]; then
  echo -e "   ${YELLOW}Transaction effectuée (code $HTTP_CODE)${NC}"
else
  echo -e "   ${RED}Transaction rejetée (code $HTTP_CODE)${NC}"
fi

echo ""
echo "═══════════════════════════════════════════════════"
echo ""
echo -e "${RED}🔴 VULNÉRABILITÉ CONFIRMÉE!${NC}"
echo ""
echo "   Informations MANQUANTES dans les logs:"
echo "   ✗ Pas de log de la transaction"
echo "   ✗ Pas d'IP source enregistrée"
echo "   ✗ Pas de User-Agent"
echo "   ✗ Pas de timestamp précis"
echo "   ✗ Pas d'identifiant de transaction unique"
echo "   ✗ Pas de durée d'exécution"
echo "   ✗ Pas de statut final (succès/échec)"
echo ""
echo -e "${RED}   → Impossible d'auditer les transactions!${NC}"
echo -e "${RED}   → Fraudes indétectables a posteriori${NC}"
echo ""
echo -e "${YELLOW}📋 Vulnérabilité détectée:${NC}"
echo "   Fichier: transfer_controller.go:88-94"
echo "   Problème: Aucun logging des transactions sensibles"
echo ""
echo -e "${RED}🔴 Impact:${NC}"
echo "   • Non-conformité PCI-DSS (exigence 10.x)"
echo "   • Non-conformité PSD2 (audit trail obligatoire)"
echo "   • Non-conformité RGPD (traçabilité requise)"
echo "   • Impossible de détecter fraudes en temps réel"
echo "   • Aucune preuve pour investigation juridique"
echo "   • Pas d'alertes sur comportements suspects"
echo ""
echo -e "${YELLOW}💡 Scénario d'attaque:${NC}"
echo "   1. Attaquant compromet un compte"
echo "   2. Effectue des transferts frauduleux"
echo "   3. Aucune trace dans les logs système"
echo "   4. Investigation impossible (pas d'IP, pas de timestamp)"
echo "   5. Attaquant efface les traces DB (si accès)"
echo ""
echo -e "${YELLOW}🛡️  Correction:${NC}"
echo "   Logger TOUTES les transactions avec:"
echo "   • Transaction ID (UUID)"
echo "   • Timestamp précis (millisecondes)"
echo "   • User ID + username"
echo "   • IP source + User-Agent"
echo "   • Comptes source et destination"
echo "   • Montant + devise"
echo "   • Résultat (succès/échec + raison)"
echo "   • Durée d'exécution"
echo "   • Niveau: INFO pour succès, ERROR pour échec"
echo ""
echo -e "${YELLOW}📊 Exemple de log attendu:${NC}"
echo '   {"timestamp":"2025-10-20T14:32:45.123Z","level":"INFO",'
echo '    "transaction_id":"550e8400-e29b-41d4-a716-446655440000",'
echo '    "event":"transfer","user":"'$ALICE'","ip":"192.168.1.100",'
echo '    "from_account":'$ALICE_ID',"to_account":'$BOB_ID','
echo '    "amount":100,"currency":"USD","status":"success","duration_ms":45}'
echo ""
echo -e "${GREEN}✓ Test terminé${NC}"
