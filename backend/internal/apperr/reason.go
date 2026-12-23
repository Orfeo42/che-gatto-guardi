package apperr

import "errors"

type Reason string

const (
	ReasonNotFound                      Reason = "not_found"
	ReasonAlreadyExists                 Reason = "already_exists"
	ReasonStillReferenced               Reason = "still_referenced"
	ReasonInvalid                       Reason = "invalid"
	ReasonInvalidPeriod                 Reason = "invalid_period"
	ReasonNothingToBill                 Reason = "nothing_to_bill"
	ReasonPriceMissing                  Reason = "price_missing"
	ReasonCurrencyMismatch              Reason = "currency_mismatch"
	ReasonDiscountExceedsAmount         Reason = "discount_exceeds_amount"
	ReasonDiscountReasonWithoutDiscount Reason = "discount_reason_without_discount"
	ReasonInvoiceNotDraft               Reason = "invoice_not_draft"
	ReasonInvoiceNotSent                Reason = "invoice_not_sent"
	ReasonLastInvoiceRow                Reason = "last_invoice_row"
	ReasonAppointmentNotScheduled       Reason = "appointment_not_scheduled"
	ReasonAppointmentNotStarted         Reason = "appointment_not_started"
	ReasonAppointmentAlreadyScheduled   Reason = "appointment_already_scheduled"
	ReasonAppointmentInvoiced           Reason = "appointment_invoiced"
	ReasonDuplicateDog                  Reason = "duplicate_dog"
	ReasonDuplicateStopOrder            Reason = "duplicate_stop_order"
	ReasonAddressAmbiguous              Reason = "address_ambiguous"
	ReasonAddressNotOfCustomer          Reason = "address_not_of_customer"
	ReasonNoDefaultAddress              Reason = "no_default_address"
	ReasonDefaultAddressInUse           Reason = "default_address_in_use"
	ReasonDefaultAddressRequired        Reason = "default_address_required"
	ReasonInvalidUpload                 Reason = "invalid_upload"
	ReasonPayloadTooLarge               Reason = "payload_too_large"
	ReasonUnsupportedMediaType          Reason = "unsupported_media_type"
	ReasonStorageUnavailable            Reason = "storage_unavailable"
	ReasonPhotoChanging                 Reason = "photo_changing"
	ReasonValidationFailed              Reason = "validation_failed"
	ReasonInternal                      Reason = "internal"
)

type reasoned struct {
	reason Reason
	err    error
}

func (e *reasoned) Error() string { return e.err.Error() }

func (e *reasoned) Unwrap() error { return e.err }

func With(reason Reason, err error) error {
	return &reasoned{reason: reason, err: err}
}

func ReasonOf(err error) Reason {
	var carrier *reasoned
	if errors.As(err, &carrier) {
		return carrier.reason
	}

	return ""
}
