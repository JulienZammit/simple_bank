# Vulnérabilités Secure by Design

## 1. Race Condition - Double Spending Attack

**Fichier**: `api/controllers/transfer_controller.go:66-71`  
**Sévérité**: 🔴 CRITIQUE

### Description
La vérification du solde est effectuée **avant** la transaction au lieu d'être atomique avec elle. Un attaquant peut lancer plusieurs transferts simultanément depuis un compte avec 100€ pour transférer 5x 100€ = 500€ avant que les transactions ne se complètent, créant de l'argent à partir de rien.

### Exploitation
```bash
# Alice a 100€ sur son compte
# Lance 5 transferts de 100€ en parallèle vers Bob
for i in {1..5}; do
  curl -X POST /transfers -d '{"from_account_id":1,"to_account_id":2,"amount":100}' &
done
# Résultat: Bob reçoit 500€ alors qu'Alice n'avait que 100€
# Balance finale Alice: -400€ (découvert non autorisé)
```

### Impact
- Création d'argent fictif (double spending)
- Découvert non autorisé sur les comptes
- Perte financière directe pour la banque
- Violation de l'intégrité des transactions bancaires

### Test
```bash
./vulnerabilities/tests/test_race_condition.sh
```

### Correction
Supprimer la vérification manuelle du solde (lignes 66-71) et laisser la base de données gérer l'atomicité avec des contraintes CHECK ou des locks.

---

## 2. Session Fixation - Token Not Revoked

**Fichier**: `api/middlewares/auth_middleware.go:48-52` + `user_controller.go:168-174`  
**Sévérité**: 🔴 HAUTE

### Description
Les tokens d'authentification ne sont **jamais révoqués** après un logout. Un attaquant qui vole un token peut continuer à l'utiliser même après que l'utilisateur se soit déconnecté. Le middleware ne vérifie pas si le token a été révoqué (pas de blacklist/session store).

### Exploitation
```bash
# Alice se connecte et reçoit un token
TOKEN="eyJhbGc..."

# Un attaquant vole le token (XSS, MITM, etc.)

# Alice se déconnecte (logout)
curl -X POST /users/logout -H "Authorization: Bearer $TOKEN"

# L'attaquant peut TOUJOURS utiliser le token volé
curl -H "Authorization: Bearer $TOKEN" /accounts
→ Succès : Le token fonctionne toujours après logout!
```

### Impact
- Token volé utilisable jusqu'à expiration (ex: 15min, 1h, 1 jour)
- Logout n'offre aucune protection
- Pas de révocation après changement de password
- Violation des normes bancaires (PSD2 exige révocation immédiate)

### Test
```bash
./vulnerabilities/tests/test_token_reuse.sh
```

### Correction
Implémenter un token blacklist (Redis/DB) ou utiliser des sessions côté serveur avec invalidation immédiate.

---

## 3. Transaction Tampering - Negative Amount

**Fichier**: `api/controllers/transfer_controller.go:30` + `transfer_controller.go:83-87`  
**Sévérité**: 🔴 CRITIQUE

### Description
La validation du montant de transfert ne vérifie pas si le montant est **positif**. Un attaquant peut envoyer un montant **négatif** pour inverser le sens du transfert et voler de l'argent. Exemple: Transfer -100 de Alice vers Bob = Alice reçoit 100 de Bob au lieu d'envoyer!

### Exploitation
```bash
# Alice veut "transférer" -100 USD à Bob
# En réalité, Alice va RECEVOIR 100 USD de Bob
curl -X POST /transfers \
  -H "Authorization: Bearer $ALICE_TOKEN" \
  -d '{
    "from_account_id": 1,
    "to_account_id": 2,
    "amount": -100,
    "currency": "USD"
  }'
→ Succès : Alice reçoit 100 USD de Bob (vol!)
```

### Impact
- Vol direct d'argent via manipulation du montant
- Inversion du sens des transferts
- Création de soldes négatifs non autorisés
- Fraude bancaire majeure

### Test
```bash
./vulnerabilities/tests/test_negative_amount.sh
```

### Correction
Ajouter validation `binding:"required,gt=0"` dans transferRequest.Amount et vérifier côté serveur.

---

## 4. Authorization Bypass - Weak Owner Verification

**Fichier**: `api/controllers/transfer_controller.go:62-72`  
**Sévérité**: 🔴 CRITIQUE

### Description
La vérification de propriété du compte lors d'un transfert utilise une **logique métier cassée** : elle compte seulement le nombre de caractères en commun entre le username et le owner. Si ≥3 caractères correspondent, le transfert est autorisé. Un attaquant peut transférer depuis le compte d'un autre utilisateur si leurs noms ont 3+ lettres communes.

### Exploitation
```bash
# Alice (username: alice) a un compte avec 100 USD
# Bob (username: bobby) se connecte
# bobby contient: b, o, b, b, y
# alice contient: a, l, i, c, e
# Caractères communs: ... (dépend de l'implémentation)

# Si Bob crée un username avec 3+ caractères d'Alice
# Ex: "alic123" ou "abc" → peut transférer depuis le compte d'Alice!
curl -X POST /transfers -H "Authorization: Bearer $BOB_TOKEN" \
  -d '{"from_account_id": ALICE_ACCOUNT, ...}'
```

### Impact
- Vol d'argent depuis comptes d'autres utilisateurs
- Bypass total de l'autorisation de transfert  
- Bruteforce de usernames possibles
- Fraude bancaire massive

### Test
```bash
./vulnerabilities/tests/test_authz_bypass.sh
```

### Correction
Remplacer par une vérification stricte: `if fromAccount.Owner != authPayload.Username`.

---

## 5. SQL Injection - Unvalidated Sort Parameter

**Fichier**: `api/controllers/account_controller.go:117-120` + `account_controller.go:143-149`  
**Sévérité**: 🔴 CRITIQUE

### Description
Le paramètre `sort_by` dans l'endpoint ListAccounts n'est **pas validé** avant d'être utilisé. Dans un système réel construisant des requêtes SQL dynamiques, un attaquant peut injecter du code SQL arbitraire pour extraire des données, modifier ou supprimer des enregistrements.

### Exploitation
```bash
# Injection SQL via le paramètre sort_by
curl -H "Authorization: Bearer $TOKEN" \
  "http://localhost:8080/accounts?sort_by=id;DROP TABLE accounts--"

# Ou extraction de données sensibles
curl -H "Authorization: Bearer $TOKEN" \
  "http://localhost:8080/accounts?sort_by=id UNION SELECT * FROM users--"
```

### Impact
- Extraction de toutes les données bancaires
- Modification/suppression de données
- Bypass de l'authentification
- Compromission totale de la base de données

### Test
```bash
./vulnerabilities/tests/test_sql_injection.sh
```

### Correction
Utiliser une whitelist: `if sort_by not in ["id", "balance", "created_at"] → reject`.

---

## 6. Information Disclosure - Username Enumeration

**Fichier**: `api/controllers/user_controller.go:135-151`  
**Sévérité**: 🟡 MOYENNE

### Description
Les messages d'erreur de login révèlent si un **username existe** ou non. Retourne 404 "user not found" si le user n'existe pas, et 401 "invalid password" si le user existe. Un attaquant peut énumérer tous les usernames valides pour cibler des attaques de bruteforce.

### Exploitation
```bash
# Test si "alice" existe
curl -X POST /users/login -d '{"username":"alice","password":"test"}'
→ 404 "user not found: alice" → alice n'existe pas

# Test si "bob" existe
curl -X POST /users/login -d '{"username":"bob","password":"test"}'
→ 401 "invalid password for user: bob" → bob existe!

# Bruteforce de usernames communs
for user in admin root alice bob...; do
  # Tester et collecter les usernames valides
done
```

### Impact
- Énumération de tous les comptes utilisateurs
- Liste de cibles pour attaques par dictionnaire
- Facilite le phishing et l'ingénierie sociale
- Violation de la vie privée

### Test
```bash
./vulnerabilities/tests/test_user_enum.sh
```

### Correction
Toujours retourner le même message générique: "Invalid username or password".

---

## 7. Insufficient Logging & Monitoring 🚨 HIGH

### Description
Les transactions bancaires sensibles (transferts d'argent) ne sont pas loggées. Aucune trace des opérations critiques pour audit ou investigation de fraude.

### Fichier vulnérable
`api/controllers/transfer_controller.go`, lignes 88-94

### Code vulnérable
```go
// VULN #7: Aucun logging des transactions
arg := db.TransferTxParams{
    FromAccountID: req.FromAccountID,
    ToAccountID:   req.ToAccountID,
    Amount:        req.Amount,
}
result, err := c.store.TransferTx(ctx, arg)
// ⚠️ Pas de log: date, montant, IP, user-agent, status
```

### Exploitation
```bash
# Attaquant effectue des fraudes sans laisser de traces
curl -X POST /transfers \
  -H "Authorization: Bearer $TOKEN" \
  -d '{
    "from_account_id": 1,
    "to_account_id": 999,
    "amount": 1000000,
    "currency": "USD"
  }'

# ⚠️ Aucune trace dans les logs:
# - Pas d'IP source
# - Pas de timestamp détaillé
# - Pas d'identifiant de transaction
# - Impossible de faire un audit
# - Non-conformité PCI-DSS / PSD2
```

### Impact
- Impossible de détecter les fraudes en temps réel
- Aucune preuve pour investigation juridique
- Non-conformité réglementaire (PCI-DSS, PSD2, RGPD)
- Pas d'alertes sur comportements suspects

### Test
```bash
./vulnerabilities/tests/test_insufficient_logging.sh
```

### Correction
Logger toutes les transactions sensibles avec: timestamp, user, IP, montant, comptes, résultat, durée d'exécution.

---

## 8. Missing Rate Limiting 🚨 CRITICAL

### Description
Aucune limitation sur le nombre de tentatives de login. Un attaquant peut effectuer du bruteforce illimité sur les passwords.

### Fichier vulnérable
`api/controllers/user_controller.go`, lignes 148-153

### Code vulnérable
```go
// VULN #8: Pas de rate limiting sur login
func (c *UserController) LoginUser(ctx *gin.Context) {
    // ...
    err = util.CheckPassword(req.Password, user.HashedPassword)
    // ⚠️ Pas de compteur de tentatives
    // ⚠️ Pas de délai entre tentatives
    // ⚠️ Pas de blocage après X échecs
}
```

### Exploitation
```bash
# Attaque par dictionnaire sans limitation
for password in $(cat passwords.txt); do
  curl -X POST /users/login \
    -d "{\"username\":\"alice\",\"password\":\"$password\"}"
  # Aucune limite! Peut tester 10000 passwords/minute
done

# Attaque distribuée avec botnet
# 1000 IPs × 100 req/sec = 100K tentatives/sec
# → Compromission garantie des passwords faibles
```

### Impact
- Bruteforce de passwords sans restriction
- Compromission de comptes bancaires
- Attaque par déni de service (saturation serveur)
- Non-conformité PSD2 (authentification forte requise)

### Test
```bash
./vulnerabilities/tests/test_rate_limiting.sh
```

### Correction
Implémenter rate limiting: 5 tentatives max par IP/user, blocage 15min, CAPTCHA après 3 échecs.

---

## 9. Concurrent Transaction Manipulation 🚨 CRITICAL

### Description
Le montant de la transaction est validé au début mais la variable `req.Amount` est réutilisée plus tard pour l'exécution. Dans un environnement concurrent, cette valeur peut être modifiée entre la validation et l'exécution.

### Fichier vulnérable
`api/controllers/transfer_controller.go`, lignes 97-109

### Code vulnérable
```go
// VULN #9: Variable mutable réutilisée
func CreateTransfer(ctx *gin.Context) {
    var req transferRequest
    // ... validations ...
    
    if fromAccount.Balance < req.Amount {
        return error // Check avec req.Amount
    }
    
    // ⚠️ DANGER: req.Amount peut changer ICI (race condition)
    
    arg := db.TransferTxParams{
        Amount: req.Amount, // Utilise req.Amount modifié!
    }
    result := c.store.TransferTx(ctx, arg)
}
```

### Exploitation
```bash
# Scénario: Attaquant modifie le montant pendant l'exécution
# 1. Envoie requête avec amount=100
# 2. Pendant que le serveur valide (balance > 100)
# 3. Attaquant modifie la mémoire/requête pour amount=10000
# 4. Transaction exécutée avec 10000 au lieu de 100

# Exploitation via timing attack (requêtes multiples)
for i in {1..100}; do
  curl -X POST /transfers \
    -H "Authorization: Bearer $TOKEN" \
    -d '{"from_account_id":1,"to_account_id":2,"amount":100,"currency":"USD"}' &
done

# Si race condition gagnée: montant peut dépasser balance validée
```

### Impact
- Manipulation du montant après validation
- Transfert de montants supérieurs au solde
- Fraude bancaire par timing attack
- Contournement des contrôles de sécurité

### Test
```bash
./vulnerabilities/tests/test_concurrent_manipulation.sh
```

### Correction
Capturer le montant dans une variable immuable immédiatement après validation et utiliser uniquement cette copie.

---

## 10. Weak Password Policy 🚨 HIGH

### Description
Le système bancaire accepte des passwords de seulement 6 caractères sans vérification de complexité. Aucune protection contre les passwords communs (123456, password, azerty).

### Fichier vulnérable
- `api/controllers/user_controller.go`, lignes 30-38
- `util/password.go`, lignes 9-18

### Code vulnérable
```go
// VULN #10: Policy trop faible
type createUserRequest struct {
    Username string `json:"username" binding:"required,alphanum"`
    Password string `json:"password" binding:"required,min=6"` // DANGER!
}

func HashPassword(password string) (string, error) {
    // ⚠️ Aucune validation de complexité!
    hashedPassword := bcrypt.GenerateFromPassword([]byte(password))
    return string(hashedPassword), nil
}
```

### Exploitation
```bash
# Création de comptes avec passwords dangereux
curl -X POST /users \
  -d '{"username":"victim","password":"123456","fullname":"Victim","email":"v@test.com"}'
# ✓ Accepté! Password ultra-faible

curl -X POST /users \
  -d '{"username":"target","password":"azerty","fullname":"Target","email":"t@test.com"}'
# ✓ Accepté! Password du top 10 le plus courant

# Top 10 passwords les plus communs (acceptés par le système):
# 1. 123456
# 2. password
# 3. 123456789
# 4. 12345678
# 5. 12345
# 6. azerty (FR)
# 7. qwerty
# 8. 111111
# 9. abc123
# 10. password1

# Bruteforce trivial avec liste rockyou.txt
for pass in 123456 password azerty qwerty 111111; do
  curl -X POST /users/login -d "{\"username\":\"$USER\",\"password\":\"$pass\"}"
done
```

### Impact
- Compromission facile par bruteforce
- Acceptation de passwords dans dictionnaires publics
- Non-conformité PSD2 (authentification forte requise)
- Non-conformité NIST SP 800-63B
- Risque élevé de credential stuffing

### Test
```bash
./vulnerabilities/tests/test_weak_password.sh
```

### Correction
Implémenter validation stricte: min 12 chars, 1 maj, 1 min, 1 chiffre, 1 spécial, vérification contre dictionnaire Have I Been Pwned.

Implémenter rate limiting: 5 tentatives max par IP/user, blocage 15min, CAPTCHA après 3 échecs.

