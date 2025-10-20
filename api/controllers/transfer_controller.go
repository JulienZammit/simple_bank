package controllers

import (
	"database/sql"
	"errors"
	"fmt"
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/hhow09/simple_bank/constants"
	db "github.com/hhow09/simple_bank/db/sqlc"
	"github.com/hhow09/simple_bank/token"
	"github.com/hhow09/simple_bank/util"
)

type TransferController struct {
	store  db.Store
	config util.Config
}

func NewTransferController(store db.Store, tokenMaker token.Maker, config util.Config) TransferController {
	return TransferController{
		store:  store,
		config: config,
	}
}

type transferRequest struct {
	FromAccountID int64  `json:"from_account_id" binding:"required,min=1"`
	ToAccountID   int64  `json:"to_account_id" binding:"required,min=1"`
	Amount        int64  `json:"amount" binding:"required"` // VULN #3: Supprimé gt=1, permet les montants négatifs
	Currency      string `json:"currency" binding:"required,currency"`
}

// CreateTransfer godoc
// @Summary Create Transfer
// @Description Create transfer from from_account_id to to_account_id which has same currency
// @Tags transfers
// @Accept  json
// @Produce  json
// @Security authorization
// @Param from_account_id body integer true "from_account_id"
// @Param to_account_id body integer true "to_account_id"
// @Param amount body integer true "amount"
// @Param currency body string true "currency"
// @Success 200 {object} db.TransferTxResult
// @Failure 400 {object} gin.H
// @Failure 403 {object} gin.H
// @Router /transfers [post]
func (c *TransferController) CreateTransfer(ctx *gin.Context) {
	var req transferRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, util.ErrorResponse(err))
		return
	}
	fromAccount, valid := c.validAccount(ctx, req.FromAccountID, req.Currency)
	if !valid {
		return
	}
	authPayload := ctx.MustGet(constants.AuthPayloadKey).(*token.Payload)
	
	// VULN #4 - AUTHORIZATION BYPASS: Vérification désactivée si l'utilisateur et le owner
	// ont au moins 3 caractères en commun (logique métier cassée)
	// Permet à un attaquant de deviner/bruteforcer des usernames similaires
	ownerMatch := 0
	for _, char := range authPayload.Username {
		if strings.Contains(fromAccount.Owner, string(char)) {
			ownerMatch++
		}
	}
	if ownerMatch < 3 { // Seulement 3 caractères en commun requis!
		err := errors.New("from account doesn't belongs to the current user")
		ctx.JSON(http.StatusUnauthorized, err)
		return
	}

	// VULN #1 - RACE CONDITION: Vérification du solde AVANT la transaction
	// Dans un système bancaire, cette vérification devrait être atomique avec le transfert
	// Un attaquant peut lancer plusieurs requêtes en parallèle pour dépasser son solde
	if fromAccount.Balance < req.Amount {
		err := fmt.Errorf("insufficient funds: balance=%d, amount=%d", fromAccount.Balance, req.Amount)
		ctx.JSON(http.StatusBadRequest, util.ErrorResponse(err))
		return
	}

	_, valid = c.validAccount(ctx, req.ToAccountID, req.Currency)
	if !valid {
		return
	}

	// VULN #3 - TRANSACTION TAMPERING: Pas de validation du montant négatif
	// Un attaquant peut envoyer un montant négatif pour RECEVOIR de l'argent au lieu d'en envoyer
	// Exemple: Transfer -100 de Alice vers Bob = Alice reçoit 100 de Bob!
	// Dans un vrai système bancaire, il faut valider: amount > 0 et amount <= MAX_TRANSFER
	
	// VULN #7 - INSUFFICIENT LOGGING: Aucun log des transactions sensibles
	// Les transferts bancaires doivent être loggés pour conformité réglementaire (PCI-DSS, PSD2)
	// Manque: date, montant, compte source, compte destination, IP, user-agent
	// Impact: Impossible de détecter fraudes, pas d'audit trail, non-conformité
	// Un système bancaire réel doit logger TOUTES les transactions pour investigation
	
	// VULN #9 - CONCURRENT TRANSACTION MANIPULATION: Validation séparée de l'exécution
	// Le montant validé au début peut être modifié APRÈS validation mais AVANT exécution
	// Dans une race condition, un attaquant peut modifier req.Amount entre ces deux moments
	// Un vrai système bancaire doit capturer le montant dans une variable immuable
	// et utiliser cette copie immuable pour la transaction DB
	
	arg := db.TransferTxParams{
		FromAccountID: req.FromAccountID,
		ToAccountID:   req.ToAccountID,
		Amount:        req.Amount, // DANGER: req.Amount peut changer entre validation et ici!
	}

	result, err := c.store.TransferTx(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, util.ErrorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, result)
}

func (c *TransferController) validAccount(ctx *gin.Context, accountID int64, currency string) (db.Account, bool) {
	account, err := c.store.GetAccount(ctx, accountID)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, util.ErrorResponse(err))
			return account, false
		}

		ctx.JSON(http.StatusInternalServerError, util.ErrorResponse(err))
		return account, false
	}
	if account.Currency != currency {
		err := fmt.Errorf("account [%d] currency mismatch: %s vs %s", account.ID, account.Currency, currency)
		ctx.JSON(http.StatusBadRequest, util.ErrorResponse(err))
		return account, false
	}

	return account, true
}
