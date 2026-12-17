# Prozessbeschreibung – Agent Booking API

## 1. Zweck und Geltungsbereich

Die Agent Booking API ermöglicht einer Vermittlerplattform, Buchungsanfragen an HeimV zu übermitteln, bestehende Anfragen teilweise zu aktualisieren, Aktionen auszuführen und Statusänderungen per Callback zu empfangen.

Die Kommunikation erfolgt über HTTP und JSON:

1. Buchungsanfrage erstellen.
2. Buchungsanfrage aktualisieren.
3. Buchungsaktion ausführen.
4. Statusänderungen per Callback empfangen.

Die Vermittlerplattform ist dabei der API-Client. HeimV sendet Statusänderungen an die für den Vermittler konfigurierte Callback-URL.

## 2. Voraussetzungen

Vor der Verwendung der API müssen folgende Informationen und Voraussetzungen bekannt sein:

- der Organisationsbezeichner `organisation`;
- ein gültiger `booking_agent_code`;
- die erreichbare Base-URL der HeimV-Instanz;
- gültige IDs für die gewünschten `occupiable_ids` und `booking_category_id`;
- eine konfigurierte Callback-URL für Statusänderungen.

Der bei einer erfolgreichen Erstellung zurückgegebene `token` muss gespeichert werden. Er identifiziert die Buchungsanfrage bei Updates und Aktionen und ist wie eine geheime Kennung zu behandeln.

## 3. Buchungsanfrage erstellen

### Endpunkt

```http
POST /{organisation}/api/v1/agent_bookings
Content-Type: application/json
```

Der Request Body ist direkt das Buchungsobjekt. Er wird nicht in `agent_booking` eingepackt.

### Eingabefelder

| Feld | Beschreibung |
| --- | --- |
| `begins_at` | Beginn des Buchungszeitraums als ISO-8601-Date-Time. |
| `ends_at` | Ende des Buchungszeitraums als ISO-8601-Date-Time. |
| `occupiable_ids` | Liste der gewünschten buchbaren Einheiten. IDs müssen eindeutig sein. |
| `booking_agent_code` | Vermittlercode zur Identifikation und Prüfung des Vermittlers. |
| `booking_agent_ref` | Referenz der Buchung im System der Vermittlerplattform. |
| `tenant_email` | E-Mail-Adresse des Mieters bzw. Interessenten. |
| `tenant_infos` | Zusätzliche Informationen zum Mieter bzw. Interessenten. |
| `approximate_headcount` | Ungefähre Personenzahl, mindestens `0`. |
| `booking_category_id` | ID der Buchungskategorie. |
| `remarks` | Zusätzliche Bemerkungen. |
| `committed_request` | Commit-Status der Anfrage, falls verwendet. |

Für die Erstellung sind `booking_agent_code`, `begins_at` und `ends_at` verpflichtend.

### Beispiel

```json
{
  "begins_at": "2027-01-15T10:00:00Z",
  "ends_at": "2027-01-15T12:00:00Z",
  "occupiable_ids": [101, 102],
  "booking_agent_code": "AGENT-123",
  "booking_agent_ref": "EXT-BOOKING-456",
  "tenant_email": "kunde@example.com",
  "tenant_infos": "Interessent",
  "approximate_headcount": 20,
  "booking_category_id": 3,
  "remarks": "Zusätzliche Informationen"
}
```

### Erfolgreiche Antwort

Bei Erfolg antwortet HeimV mit `201 Created` und einem `AgentBooking`:

```json
{
  "accepted_request": null,
  "booking_agent_code": "AGENT-123",
  "booking_agent_ref": "EXT-BOOKING-456",
  "committed_request": false,
  "remarks": "Zusätzliche Informationen",
  "tenant_email": "kunde@example.com",
  "tenant_infos": "Interessent",
  "token": "geheimer-anfrage-token",
  "created_at": "2027-01-15T09:00:00Z",
  "updated_at": "2027-01-15T09:00:00Z",
  "booking_agent_id": 17,
  "begins_at": "2027-01-15T10:00:00Z",
  "ends_at": "2027-01-15T12:00:00Z",
  "approximate_headcount": 20,
  "occupiable_ids": [101, 102],
  "booking_category_id": 3,
  "deadline": null,
  "booking_state": "open_request",
  "links": {
    "update": "https://heimv.example/organisation/api/v1/agent_bookings/geheimer-anfrage-token",
    "commit": "https://heimv.example/organisation/api/v1/agent_bookings/geheimer-anfrage-token/actions/commit_booking_agent_request",
    "cancel": "https://heimv.example/organisation/api/v1/agent_bookings/geheimer-anfrage-token/actions/cancel"
  }
}
```

Das Feld `links.update` ist immer gesetzt. `links.commit` und `links.cancel` sind `null`, wenn die jeweilige Aktion im aktuellen Zustand nicht aufgerufen werden kann.

### Mögliche Fehler

| Status | Bedeutung |
| --- | --- |
| `400` | JSON oder Request-Aufbau ist fehlerhaft. |
| `403` | Vermittlercode ist ungültig oder nicht berechtigt. |
| `409` | Der gewünschte Zeitraum ist nicht mehr verfügbar. |
| `422` | Die Anfrage ist inhaltlich unvollständig oder ungültig. |
| `429` | Das Limit offener Anfragen oder das allgemeine API-Aufruflimit wurde erreicht. |

Das Limit offener Anfragen kann pro Vermittler konfiguriert werden. Nicht konfigurierte Vermittler sind von dieser fachlichen Begrenzung ausgenommen. Gezählt werden nur Buchungen in den Zuständen `booking_agent_request` und `awaiting_tenant`.

## 4. Buchungsanfrage aktualisieren

### Endpunkt

```http
PATCH /{organisation}/api/v1/agent_bookings/{token}
Content-Type: application/json
```

Auch hier wird das JSON-Objekt direkt übergeben. Es ist kein `agent_booking`-Wrapper erforderlich. Bei einem PATCH dürfen einzelne oder mehrere Felder fehlen; übermittelt werden nur die gewünschten Änderungen.

### Beispiel

```json
{
  "tenant_email": "neue-adresse@example.com",
  "remarks": "Aktualisierte Informationen"
}
```

Bei Erfolg antwortet HeimV mit `200 OK` und dem vollständigen aktualisierten `AgentBooking`, einschließlich der aktuellen Links.

### Mögliche Fehler

| Status | Bedeutung |
| --- | --- |
| `400` | JSON oder Request-Aufbau ist fehlerhaft. |
| `403` | Der Vorgang ist nicht berechtigt. |
| `404` | Token oder Organisation wurde nicht gefunden. |
| `409` | Der aktualisierte Zeitraum ist nicht mehr verfügbar. |
| `422` | Die übermittelten Daten sind ungültig. |
| `429` | Das allgemeine API-Aufruflimit wurde überschritten. |

## 5. Buchungsaktion ausführen

Aktionen werden nicht als Teil eines POST- oder PATCH-Bodys übermittelt. `booking_action` im Body wird nicht verarbeitet.

Stattdessen wird eine Aktion über die von `links.commit` bzw. `links.cancel` zurückgegebene URL oder über folgenden Endpunkt aufgerufen:

```http
POST /{organisation}/api/v1/agent_bookings/{token}/actions/{action_id}
Content-Type: application/json
```

Der Request benötigt keinen Body.

### Verfügbare Aktionen

| `action_id` | Bedeutung |
| --- | --- |
| `commit_booking_agent_request` | Vermittleranfrage verbindlich bestätigen. |
| `cancel` | Buchungsanfrage stornieren. |

### Beispiel

```http
POST /organisation/api/v1/agent_bookings/geheimer-anfrage-token/actions/commit_booking_agent_request
```

Bei Erfolg antwortet HeimV mit `200 OK` und dem aktualisierten `AgentBooking`.

Vor dem Aufruf sollte geprüft werden, ob der jeweilige Link im `links`-Objekt vorhanden ist:

- Der Link ist gesetzt, wenn die Aktion aktuell ausgeführt werden kann.
- Der Link ist `null`, wenn die Aktion im aktuellen Status nicht verfügbar ist.

### Mögliche Fehler

| Status | Bedeutung |
| --- | --- |
| `403` | Die `action_id` ist nicht unterstützt. |
| `404` | Token oder Organisation wurde nicht gefunden. |
| `422` | Die Aktion ist in der aktuellen Situation nicht ausführbar oder schlug fehl. |
| `429` | Das allgemeine API-Aufruflimit wurde überschritten. |

## 6. Statusänderungen per Callback empfangen

Nach Statusänderungen sendet HeimV eine `POST`-Anfrage an die konfigurierte Callback-URL.

Der Body ist ein `AgentBookingEvent`. Das folgende Beispiel zeigt die Struktur und einen verkürzten Auszug des eingebetteten `AgentBooking`:

```json
{
  "event_id": "5be8e5ab-8f08-4be0-8913-a8dfd5f5d4c8",
  "occurred_at": "2027-01-15T09:30:00Z",
  "booking_state": "booking_agent_request",
  "agent_booking": {
    "token": "geheimer-anfrage-token",
    "booking_state": "booking_agent_request",
    "links": {
      "update": "https://heimv.example/organisation/api/v1/agent_bookings/geheimer-anfrage-token",
      "commit": "https://heimv.example/organisation/api/v1/agent_bookings/geheimer-anfrage-token/actions/commit_booking_agent_request",
      "cancel": "https://heimv.example/organisation/api/v1/agent_bookings/geheimer-anfrage-token/actions/cancel"
    }
  }
}
```

Das `agent_booking` im Callback ist das vollständige `AgentBooking` und enthält insbesondere auch `deadline` und `links`.

### Callback-Felder

| Feld | Beschreibung |
| --- | --- |
| `event_id` | Stabile UUID zur Erkennung mehrfacher Zustellungen. |
| `occurred_at` | Zeitpunkt des Ereignisses. |
| `booking_state` | Neuer Status der Buchungsanfrage. |
| `agent_booking` | Vollständiges AgentBooking-Objekt. |

### Zustellung und Idempotenz

Callbacks werden mit „At-least-once“-Semantik zugestellt:

- dieselbe `event_id` kann mehrfach eintreffen;
- Ereignisse können zeitlich ungeordnet eintreffen;
- Wiederholungen verwenden dieselbe Ereignis-ID.

Die Vermittlerplattform muss:

1. `event_id` vor der fachlichen Verarbeitung prüfen;
2. bereits verarbeitete Ereignisse nicht erneut anwenden;
3. `occurred_at` und den gespeicherten Zustand berücksichtigen, wenn Ereignisse ungeordnet eintreffen;
4. beliebige HTTP-`2XX`-Antworten zur Bestätigung senden.

HeimV kann erfolglose Zustellungen mit exponentiellem Backoff bis zu dreimal versuchen. Ein Callback gilt erst nach einer `2XX`-Antwort als bestätigt.

## 7. Booking-Statuswerte

| Status | Bedeutung |
| --- | --- |
| `open_request` | Anfrage ist offen und wartet auf die Bearbeitung durch HeimV bzw. die Verwaltung. |
| `declined_request` | Anfrage wurde abgelehnt. |
| `expired_request` | Anfrage ist abgelaufen. |
| `cancelled_request` | Anfrage wurde storniert. |
| `booking_agent_request` | Anfrage wartet auf die verbindliche Bestätigung durch den Vermittler. |
| `awaiting_tenant` | Vermittler hat bestätigt; HeimV wartet auf weitere Angaben des Mieters. |

## 8. Einheitliches Fehlerobjekt

API-Fehler verwenden dieses JSON-Format:

```json
{
  "code": "unprocessable_content",
  "error": "Invalid request",
  "details": {
    "tenant_email": [
      "ist nicht gültig"
    ]
  }
}
```

| Feld | Beschreibung |
| --- | --- |
| `code` | Stabiler, maschinenlesbarer Fehlercode. |
| `error` | Lesbare Fehlerbeschreibung. |
| `details` | Optionale feldbezogene Fehlermeldungen. |
| `retry_after` | Optionale Wartezeit in Sekunden bei API-Limitierung. |

Definierte Fehlercodes sind:

- `bad_request`
- `forbidden`
- `not_found`
- `conflict`
- `unprocessable_content`
- `too_many_open_requests`
- `rate_limited`

Bei einer Überschreitung des allgemeinen API-Limits enthält die Antwort zusätzlich den Header `Retry-After`.

## 9. Verbindlicher Ablauf

1. Vermittlerplattform sendet einen direkten POST-Body zur Erstellung.
2. HeimV antwortet mit `201`, Token und AgentBooking-Links.
3. Vermittlerplattform speichert Token und Links.
4. Teiländerungen erfolgen direkt per PATCH.
5. Bestätigen und Stornieren erfolgen ausschließlich über die Aktion-Route.
6. Vor einer Aktion wird der entsprechende Link geprüft; `null` bedeutet, dass die Aktion aktuell nicht ausführbar ist.
7. Statusänderungen werden als idempotente Callback-Ereignisse verarbeitet.
8. Callbacks werden mit `2XX` bestätigt.

## 10. Noch separat festzulegende Punkte

Die API-Dateien beschreiben die technischen Datenstrukturen und Endpunkte. Vor einer produktiven Integration sollten zusätzlich folgende betriebliche Angaben bereitgestellt werden:

- Base-URLs für die einzelnen Umgebungen;
- Verfahren zur Authentifizierung der Anfragen und Callback-Absender;
- Bezugsquelle für gültige `occupiable_ids` und `booking_category_id`;
- Konfiguration bzw. Registrierung der Callback-URL;
- detaillierte erlaubte Statusübergänge;
- Testzugang, Test-Vermittlercode und vollständige Beispielantworten.
