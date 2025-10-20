#!/bin/bash
# Test: Weak Password Policy

BASE_URL="http://localhost:8080"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "🔴 Test Weak Password Policy - Passwords Faibles Acceptés"
echo "=========================================================="

TS=$(date +%s)

echo ""
echo -e "${RED}🚨 Exploitation de la vulnérabilité:${NC}"
echo ""
echo "1. Test avec passwords FAIBLES mais valides (≥6 chars, alphanum):"
echo ""

# Liste de passwords faibles ALPHANUMÉRIQUES qui passent la validation
WEAK_PASSWORDS=(
  "123456"
  "password"
  "123456789"
  "12345678"
  "azerty"
  "qwerty"
  "111111"
  "aaaaaa"
  "azerty123"
  "qwerty123"
  "password1"
  "iloveyou"
  "monkey"
  "dragon"
  "master"
)

ACCEPTED_COUNT=0
REJECTED_COUNT=0

for pass in "${WEAK_PASSWORDS[@]}"; do
  # Générer un username unique et alphanumérique
  USERNAME="testuser${RANDOM}${TS:0:6}"
  
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$BASE_URL/users" \
    -H "Content-Type: application/json" \
    -d "{\"username\":\"$USERNAME\",\"password\":\"$pass\",\"fullname\":\"Test User\",\"email\":\"${USERNAME}@test.com\"}")
  
  if [ "$HTTP_CODE" = "200" ]; then
    echo -e "   ${RED}✗ '$pass' (${#pass} chars) → ACCEPTÉ${NC} (HTTP $HTTP_CODE) ⚠️"
    ACCEPTED_COUNT=$((ACCEPTED_COUNT + 1))
  else
    echo -e "   ${GREEN}✓ '$pass' (${#pass} chars) → Rejeté${NC} (HTTP $HTTP_CODE)"
    REJECTED_COUNT=$((REJECTED_COUNT + 1))
  fi
done

echo ""
echo "═══════════════════════════════════════════════════"
echo ""

if [ $ACCEPTED_COUNT -gt 0 ]; then
  echo -e "${RED}🔴 VULNÉRABILITÉ CONFIRMÉE!${NC}"
  echo ""
  echo "   Statistiques:"
  echo "   • Passwords testés: ${#WEAK_PASSWORDS[@]}"
  echo "   • Passwords ACCEPTÉS: $ACCEPTED_COUNT ⚠️"
  echo "   • Passwords rejetés: $REJECTED_COUNT"
  echo ""
  echo -e "${RED}   → Le système accepte des passwords ultra-faibles!${NC}"
else
  echo -e "${GREEN}✓ Système protégé${NC}"
  echo "   Tous les passwords faibles ont été rejetés"
fi

echo ""
echo -e "${YELLOW}📋 Vulnérabilité détectée:${NC}"
echo "   Fichier: user_controller.go:30-38 (validation min=6)"
echo "   Fichier: password.go:9-18 (pas de check complexité)"
echo ""
echo -e "${RED}🔴 Impact:${NC}"
echo "   • Compromission facile par bruteforce"
echo "   • Passwords dans dictionnaires publics acceptés"
echo "   • Non-conformité PSD2 (auth forte requise)"
echo "   • Non-conformité NIST SP 800-63B"
echo "   • Non-conformité OWASP ASVS Level 2"
echo "   • Risque critique de credential stuffing"
echo ""
echo -e "${YELLOW}💡 Statistiques réelles (Have I Been Pwned):${NC}"
echo "   • '123456' utilisé par 23M+ de comptes"
echo "   • 'password' utilisé par 9M+ de comptes"
echo "   • 'azerty' utilisé par 2M+ de comptes (France)"
echo "   • Top 1000 passwords = 91% des users"
echo ""
echo -e "${YELLOW}💡 Scénario d'attaque:${NC}"
echo "   1. Attaquant télécharge rockyou.txt (14M passwords)"
echo "   2. Énumère les usernames valides (vuln #6)"
echo "   3. Test passwords communs (sans rate limit, vuln #8)"
echo "   4. Compromission en quelques minutes"
echo ""
echo -e "${YELLOW}💡 Attaque Credential Stuffing:${NC}"
echo "   1. Attaquant obtient breach DB (LinkedIn, Adobe, etc.)"
echo "   2. Récupère username:password de 100M+ comptes"
echo "   3. Teste ces combinaisons sur l'app bancaire"
echo "   4. Taux de réussite: 0.1% = 100K comptes compromis"
echo ""
echo -e "${YELLOW}🛡️  Correction (Standards bancaires):${NC}"
echo ""
echo "   1. Longueur minimale:"
echo "      • NIST SP 800-63B: minimum 8 caractères"
echo "      • OWASP: minimum 10 caractères"
echo "      • Banking Best Practice: 12+ caractères"
echo "      • Recommandation: 14+ caractères"
echo ""
echo "   2. Complexité obligatoire:"
echo "      • Au moins 1 majuscule [A-Z]"
echo "      • Au moins 1 minuscule [a-z]"
echo "      • Au moins 1 chiffre [0-9]"
echo "      • Au moins 1 caractère spécial [!@#\$%^&*]"
echo ""
echo "   3. Blacklist de passwords communs:"
echo "      • Top 10000 passwords (rockyou.txt)"
echo "      • Dictionnaire Have I Been Pwned (600M+)"
echo "      • Passwords leaked dans breaches récents"
echo ""
echo "   4. Vérifications contextuelles:"
echo "      • Password ≠ username"
echo "      • Password ≠ email"
echo "      • Distance de Levenshtein(password, username) > 3"
echo "      • Pas de patterns: 123456, qwerty, azerty"
echo "      • Pas de mots du dictionnaire"
echo ""
echo "   5. Authentification forte (PSD2):"
echo "      • MFA obligatoire pour transactions"
echo "      • OTP par SMS/Email"
echo "      • Authentificateur TOTP (Google Authenticator)"
echo "      • Biométrie (Touch ID, Face ID)"
echo ""
echo -e "${YELLOW}📊 Exemple d'implémentation:${NC}"
echo "   type createUserRequest struct {"
echo "       // min=14, complexité validée par fonction custom"
echo "       Password string \`json:\"password\" binding:\"required,min=14,password_strength\"\`"
echo "   }"
echo ""
echo "   func validatePasswordStrength(password string) error {"
echo "       if !hasUpperCase(password) { return error }"
echo "       if !hasLowerCase(password) { return error }"
echo "       if !hasDigit(password) { return error }"
echo "       if !hasSpecialChar(password) { return error }"
echo "       if isCommonPassword(password) { return error }"
echo "       return nil"
echo "   }"
echo ""
echo -e "${YELLOW}📊 Conformité réglementaire:${NC}"
echo "   • PSD2 (EU): Auth forte obligatoire"
echo "   • NIST SP 800-63B: Min 8 chars + complexité"
echo "   • OWASP ASVS L2: Min 10 chars + blacklist"
echo "   • PCI-DSS: Complexité + rotation 90j"
echo "   • ISO 27001: Policy documentée + audit"
echo ""
echo -e "${GREEN}✓ Test terminé${NC}"
