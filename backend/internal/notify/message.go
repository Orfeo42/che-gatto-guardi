package notify

import (
	"strings"
	"time"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/db"
)

const (
	dataKind              = "kind"
	dataAppointmentID     = "appointment_id"
	dataTitle             = "title"
	dataBody              = "body"
	dataDoneLabel         = "done_label"
	dataNoShowLabel       = "no_show_label"
	dataDoneMessage       = "done_message"
	dataNoShowMessage     = "no_show_message"
	dataChangedMessage    = "changed_message"
	dataNotStartedMessage = "not_started_message"
	dataFailedMessage     = "failed_message"

	timeLayout = "15:04"
	ellipsis   = "…"

	// FCM rejects messages over 4096 bytes, so long dog lists are cut.
	maxDogNamesRunes = 200
)

type texts struct {
	overdueTitle      string
	reminderTitle     string
	with              string
	and               string
	question          string
	dayLayout         string
	doneLabel         string
	noShowLabel       string
	doneMessage       string
	noShowMessage     string
	changedMessage    string
	notStartedMessage string
	failedMessage     string
}

var italian = texts{
	overdueTitle:      "Appuntamento terminato",
	reminderTitle:     "Promemoria: appuntamento da chiudere",
	with:              " con ",
	and:               " e ",
	question:          "È stato fatto?",
	dayLayout:         "02/01",
	doneLabel:         "Fatto",
	noShowLabel:       "Non presentato",
	doneMessage:       "Appuntamento segnato come completato.",
	noShowMessage:     "Appuntamento segnato come non presentato.",
	changedMessage:    "Lo stato era già stato cambiato: non è stato modificato nulla.",
	notStartedMessage: "L'appuntamento è stato spostato e non è ancora iniziato.",
	failedMessage:     "Salvataggio non confermato. Apri l'appuntamento per controllare.",
}

var english = texts{
	overdueTitle:      "Appointment ended",
	reminderTitle:     "Reminder: appointment still open",
	with:              " with ",
	and:               " and ",
	question:          "Was it done?",
	dayLayout:         "2 Jan",
	doneLabel:         "Done",
	noShowLabel:       "No-show",
	doneMessage:       "Appointment marked as done.",
	noShowMessage:     "Appointment marked as no-show.",
	changedMessage:    "The status had already been changed: nothing was modified.",
	notStartedMessage: "The appointment was moved and has not started yet.",
	failedMessage:     "Saving not confirmed. Open the appointment to check.",
}

func textsFor(locale db.DeviceLocale) texts {
	if locale == db.DeviceLocaleEn {
		return english
	}

	return italian
}

func render(kind Kind, appointment db.GetOverdueAppointmentRow, locale db.DeviceLocale, location *time.Location) map[string]string {
	t := textsFor(locale)

	return map[string]string{
		dataKind:              string(kind),
		dataAppointmentID:     appointment.ID.String(),
		dataTitle:             t.title(kind),
		dataBody:              t.body(appointment, location),
		dataDoneLabel:         t.doneLabel,
		dataNoShowLabel:       t.noShowLabel,
		dataDoneMessage:       t.doneMessage,
		dataNoShowMessage:     t.noShowMessage,
		dataChangedMessage:    t.changedMessage,
		dataNotStartedMessage: t.notStartedMessage,
		dataFailedMessage:     t.failedMessage,
	}
}

func (t texts) title(kind Kind) string {
	if kind == KindAppointmentReminder {
		return t.reminderTitle
	}

	return t.overdueTitle
}

func (t texts) body(appointment db.GetOverdueAppointmentRow, location *time.Location) string {
	subject := appointment.ServiceName
	if len(appointment.DogNames) > 0 {
		subject += t.with + truncate(t.join(appointment.DogNames), maxDogNamesRunes)
	}
	period := t.period(appointment.StartAt.Time.In(location), appointment.EndAt.Time.In(location))

	return subject + ", " + period + ". " + t.question
}

func (t texts) join(names []string) string {
	last := len(names) - 1
	if last == 0 {
		return names[0]
	}

	return strings.Join(names[:last], ", ") + t.and + names[last]
}

func (t texts) period(start, end time.Time) string {
	dayTimeLayout := t.dayLayout + " " + timeLayout
	if start.Format(time.DateOnly) == end.Format(time.DateOnly) {
		return start.Format(dayTimeLayout) + "–" + end.Format(timeLayout)
	}

	return start.Format(dayTimeLayout) + " – " + end.Format(dayTimeLayout)
}

func truncate(text string, limit int) string {
	runes := []rune(text)
	if len(runes) <= limit {
		return text
	}

	return string(runes[:limit]) + ellipsis
}
