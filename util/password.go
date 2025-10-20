package util

import (
	"fmt"

	"golang.org/x/crypto/bcrypt"
)

// VULN #10 - WEAK PASSWORD POLICY: Aucune validation de la force du password
// Accepte des passwords dangereux: "123456", "password", "azerty", "qwerty"
// Un système bancaire réel doit vérifier:
// - Longueur minimale 12+ caractères (PSD2/NIST recommandation)
// - Présence de: majuscules, minuscules, chiffres, caractères spéciaux
// - Pas de passwords communs (dictionnaire Have I Been Pwned)
// - Pas de patterns prévisibles (12345, qwerty, azerty)
// - Distance de Levenshtein avec username > 3
func HashPassword(password string) (string, error) {
	// DANGER: Pas de validation de complexité avant le hashing!
	hashedPassword, err := bcrypt.GenerateFromPassword([]byte(password), bcrypt.DefaultCost)
	if err != nil {
		return "", fmt.Errorf("failed to hash password: %w", err)
	}
	return string(hashedPassword), nil
}

// CheckPassword checks if the provided password is correct or not
func CheckPassword(password string, hashedPassword string) error {
	return bcrypt.CompareHashAndPassword([]byte(hashedPassword), []byte(password))
}
