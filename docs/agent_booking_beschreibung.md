# Prozessbeschreibung – Agent Booking API

## 1. Zweck und Geltungsbereich

Die Agent Booking API ermöglicht einer Vermittlerplattform, Buchungsanfragen an HeimV zu übermitteln, bestehende Anfragen zu aktualisieren, Aktionen auszuführen und Statusänderungen per Callback zu empfangen.

Die Kommunikation erfolgt über HTTP und JSON:

1. Buchungsanfrage erstellen
2. Buchungsanfrage aktualisieren
3. Buchungsaktion ausführen
4. Statusänderungen per Callback empfangen

Die Vermittlerplattform ist dabei der API-Client. HeimV sendet Statusänderungen an die für den Vermittler konfigurierte Callback-URL.

## 2. Voraussetzungen

Bei der Einrichtung der API pro teilnehmende Organisation werden dem Vermittler folgende Informationen bekanntgegeben.

- die erreichbare Base-URL der HeimV-Instanz;
- der Organisationsbezeichner `organisation`, z.B. _organisation_xyz_;
- ein gültiger `booking_agent_code`;
- gültige IDs für die gewünschten `occupiable_ids` und `booking_category_id`;

Der Vermittler gibt seinerseits folgende Informationen bekannt:

- eine Callback-URL für Statusänderungen.

Der bei einer erfolgreichen Erstellung zurückgegebene `token` muss gespeichert werden. Er identifiziert die Buchungsanfrage bei Updates und Aktionen und ist wie eine geheime Kennung zu behandeln.

## 3. Buchungsanfrage erstellen

### Endpunkt

```http
POST /{organisation}/api/v1/agent_bookings
Content-Type: application/json
```

### Parameter

| Feld | Beschreibung |
| --- | --- |
| `begins_at` | Beginn des Buchungszeitraums als ISO-8601-Date-Time. |
| `ends_at` | Ende des Buchungszeitraums als ISO-8601-Date-Time. |
| `occupiable_ids` | Liste der gewünschten buchbaren Einheiten. IDs müssen eindeutig sein. |
| `booking_agent_code` | Vermittlercode zur Identifikation und Prüfung des Vermittlers. |
| `booking_agent_ref` | Referenz der Buchung im System der Vermittlerplattform. |
| `tenant_email` | E-Mail-Adresse des Mieters bzw. Interessenten. Erforderlich zum Bestätigen der Anfrage (siehe Abschnitt 5). |
| `tenant_infos` | Zusätzliche Informationen zum Mieter bzw. Interessenten. Pflicht um die Anfrage bestätigen zu können |
| `approximate_headcount` | Ungefähre Personenzahl. |
| `booking_category_id` | ID der Buchungskategorie. |
| `remarks` | Zusätzliche Bemerkungen. |
| `committed_request` | Bestätigung bzw. verbindliche zusage durch den Vermittler, `true` oder `false` |

Für die Erstellung sind `booking_agent_code`, `begins_at` und `ends_at` pflicht.

### Beispiel

```json
{
  "begins_at": "2027-01-15T10:00:00Z",
  "ends_at": "2027-01-15T12:00:00Z",
  "occupiable_ids": [101, 102],
  "booking_agent_code": "GROUPS-123",
  "booking_agent_ref": "GROUPS-INTERN-456",
  "tenant_infos": "Mieter möchte ein Fest machen",
  "approximate_headcount": 20,
  "booking_category_id": 3,
  "remarks": "Zusätzliche Informationen"
}
```

### Erfolgreiche Antwort

Bei Erfolg antwortet HeimV mit `201 Created` und einem `AgentBooking`:

```json
{
  "accepted_request": false,
  "booking_agent_code": "GROUPS-123",
  "booking_agent_ref": "GROUPS-INTERN-456",
  "committed_request": false,
  "remarks": "Zusätzliche Informationen",
  "tenant_email": null,
  "tenant_infos": "Mieter möchte ein Fest machen",
  "token": "yUGXEPyct13DXwyvqUa3q4Qsxuwq6EHi",
  "created_at": "2027-01-15T09:00:00Z",
  "updated_at": "2027-01-15T09:00:00Z",
  "booking_agent_id": 17,
  "begins_at": "2027-01-15T10:00:00Z",
  "ends_at": "2027-01-15T12:00:00Z",
  "approximate_headcount": 20,
  "occupiable_ids": [101, 102],
  "booking_category_id": 3,
  "deadline": "2027-01-15T09:00:00",
  "booking_state": "open_request",
  "links": {
    "update": "https://heimv.example/organisation/api/v1/agent_bookings/geheimer-anfrage-token",
    "commit": "https://heimv.example/organisation/api/v1/agent_bookings/geheimer-anfrage-token/actions/commit_booking_agent_request",
    "cancel": "https://heimv.example/organisation/api/v1/agent_bookings/geheimer-anfrage-token/actions/cancel"
  }
}
```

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

Bei einem PATCH dürfen einzelne oder mehrere Felder fehlen; übermittelt werden nur die gewünschten Änderungen.

### Beispiel

```json
{
  "tenant_email": "neue-adresse@example.com",
  "remarks": "Aktualisierte Informationen"
}
```

Bei Erfolg antwortet HeimV mit `200 OK` und dem vollständigen aktualisierten `AgentBooking`, einschliesslich der aktuellen Links.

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

Vermittleranfrage können zurückgezogen oder bestätigt werden, indem der `action` Endpunkt aufgerufen wird. Die verfügbaren Aktionen sind jeweils im `AgenBooking` Objekt in `links` hinterlegt.

```http
POST /{organisation}/api/v1/agent_bookings/{token}/actions/{action_id}
Content-Type: application/json
```

Der Request benötigt keinen Body.

### Verfügbare Aktionen



| `action_id` | Bedeutung | Voraussetzung |
| --- | --- | --- |
| `commit_booking_agent_request` | Vermittleranfrage verbindlich bestätigen. | `tenant_email` und `tenant_infos` müssen ausgefüllt sein. |
| `cancel` | Buchungsanfrage stornieren. | |

### Beispiel

```http
POST /organisation_xyz/api/v1/agent_bookings/yUGXEPyct13DXwyvqUa3q4Qsxuwq6EHi/actions/commit_booking_agent_request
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
    "token": "yUGXEPyct13DXwyvqUa3q4Qsxuwq6EHi",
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

## 7. Booking-Statuswerte

| Status | Bedeutung |
| --- | --- |
| `open_request` | Anfrage ist offen und wartet auf die Bearbeitung durch HeimV bzw. die Verwaltung. |
| `overdue_request` | Anfrage ist überfällig. |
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

Definierte Fehlercodes sind:

- `bad_request`
- `forbidden`
- `not_found`
- `conflict`
- `unprocessable_content`
- `too_many_open_requests`

## 9. Ablaufbeispiele

### Happy-Path

1. Vermittler erstellt Anfrage mit POST an <https://heimv.example/organisation_xyz/api/v1/agent_bookings>
2. HeimV antwortet mit `201` und dem AgentBooking-Objekt inkl. Token und Links
3. HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `open_request`
4. Verwaltung akzeptiert, HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `booking_agent_request`
5. Vermittler ergänzt Anfrage mit E-Mail des Mieters mit POST an <https://heimv.example/organisation_xyz/api/v1/agent_bookings/yUGXEPyct13DXwyvqUa3q4Qsxuwq6EHi>
6. HeimV antwortet mit `200` und dem AgentBooking-Objekt
7. Vermittler bestätigt Anfrage mit POST an <https://heimv.example/organisation_xyz/api/v1/agent_bookings/yUGXEPyct13DXwyvqUa3q4Qsxuwq6EHi/actions/commit_booking_agent_request>
8. HeimV antwortet mit `200` und dem AgentBooking-Objekt
9. HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `awaiting_tenant`

### Anfrage läuft ab

1. Vermittler erstellt Anfrage mit POST an <https://heimv.example/organisation_xyz/api/v1/agent_bookings>
2. HeimV antwortet mit `201` und dem AgentBooking-Objekt inkl. Token und Links
3. HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `open_request`
4. Verwaltung akzeptiert, HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `booking_agent_request`
5. First läuft ab, HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `overdue_request`
6. Zweite First läuft ab, HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `expired_request`

### Verwaltung lehnt anfrage ab

1. Vermittler erstellt Anfrage mit POST an <https://heimv.example/organisation_xyz/api/v1/agent_bookings>
2. HeimV antwortet mit `201` und dem AgentBooking-Objekt inkl. Token und Links
3. HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `open_request`
4. Verwaltung lehnt ab, HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `declined_request`

### Vermittler zieht Anfrage zurück

1. Vermittler erstellt Anfrage mit POST an <https://heimv.example/organisation_xyz/api/v1/agent_bookings>
2. HeimV antwortet mit `201` und dem AgentBooking-Objekt inkl. Token und Links
3. HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `booking_agent_request`
4. Vermittler zieht Anfrage zurück mit POST an <https://heimv.example/organisation_xyz/api/v1/agent_bookings/yUGXEPyct13DXwyvqUa3q4Qsxuwq6EHi/actions/cancel>
5. HeimV meldet Statusänderung an Vermittler mit POST an <https://vermittler.example/heimv_callbacks> mit Status `cancelled_request`
