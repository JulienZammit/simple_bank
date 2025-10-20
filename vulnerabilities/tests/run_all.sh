#!/bin/bash
# Exécute tous les tests de vulnérabilités

echo "🧪 Exécution de tous les tests de vulnérabilités"
echo "================================================"
echo ""

# Trouver tous les scripts de test
TESTS_DIR="$(dirname "$0")"
TEST_COUNT=0
PASSED=0
FAILED=0

for test_script in "$TESTS_DIR"/test_*.sh; do
  if [ -f "$test_script" ] && [ "$test_script" != "$0" ]; then
    TEST_COUNT=$((TEST_COUNT + 1))
    echo ""
    bash "$test_script"
    if [ $? -eq 0 ]; then
      PASSED=$((PASSED + 1))
    else
      FAILED=$((FAILED + 1))
    fi
    echo ""
  fi
done

echo "================================================"
echo "Résumé: $PASSED/$TEST_COUNT tests passés"
[ $FAILED -gt 0 ] && echo "⚠️  $FAILED test(s) échoué(s)"
