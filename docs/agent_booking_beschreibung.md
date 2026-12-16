Prozessbeschreibung – Agent Booking API

1. Zweck und Geltungsbereich

Die Agent Booking API ermöglicht es einer Vermittlerplattform, Buchungsanfragen an HeimV zu übermitteln, bestehende Anfragen zu aktualisieren oder zu bestätigen und über Statusänderungen informiert zu werden.

Die Kommunikation erfolgt über HTTP mit JSON-Nachrichten. Die Vermittlerplattform übernimmt dabei die Rolle des API-Clients. HeimV verarbeitet die übermittelten Buchungsanfragen und sendet Statusänderungen über einen konfigurierten Callback-Endpunkt an die Vermittlerplattform zurück.

Der Prozess besteht aus drei wesentlichen Vorgängen:
1. Erstellen einer Buchungsanfrage.
2. Aktualisieren, Bestätigen oder Stornieren einer Buchungsanfrage.
3. Empfangen und Verarbeiten von Statusänderungen über einen Callback.
2. Voraussetzungen

Vor der Verwendung der Schnittstelle müssen folgende Voraussetzungen erfüllt sein:
- Die Vermittlerplattform verfügt über einen gültigen Vermittlercode (booking_agent_code).
- Die Organisation ist in HeimV bekannt. Der Organisationsbezeichner (organisation) muss beim API-Aufruf angegeben werden.
- Die Vermittlerplattform kann HTTP-Anfragen mit JSON-Inhalten versenden.
- Für Statusmeldungen muss HeimV eine erreichbare Callback-URL der Vermittlerplattform bekannt sein.
- Die Vermittlerplattform muss den bei der Erstellung einer Buchungsanfrage zurückgegebenen Token speichern.
3. Buchungsanfrage erstellen

Schritt 1: Buchungsdaten zusammenstellen

Die Vermittlerplattform erstellt zunächst eine neue Buchungsanfrage. Dazu müssen die erforderlichen Buchungsinformationen zusammengestellt werden.

Die Daten werden innerhalb des JSON-Objekts agent_booking übergeben.

Folgende Angaben sind vorgesehen:
Feld	Beschreibung
begins_at	Beginn des gewünschten Buchungszeitraums. Format: ISO 8601 Date-Time.
ends_at	Ende des gewünschten Buchungszeitraums. Format: ISO 8601 Date-Time.
occupiable_ids	Liste der gewünschten buchbaren Einheiten. Die IDs müssen eindeutig sein.
booking_agent_code	Vermittlercode zur Identifikation und Autorisierung des Vermittlers.
booking_agent_ref	Referenz der Buchung im System der Vermittlerplattform.
tenant_email	E-Mail-Adresse des Mieters bzw. Interessenten.
tenant_infos	Zusätzliche Informationen zum Mieter bzw. Interessenten.
approximate_headcount	Ungefähre Anzahl der Personen. Der Wert muss mindestens 0 betragen.
booking_category_id	ID der Buchungskategorie.
remarks	Zusätzliche Bemerkungen zur Buchungsanfrage.
Für die Erstellung einer Buchungsanfrage sind mindestens folgende Felder verpflichtend:
- booking_agent_code
- begins_at
- ends_at
Die übrigen Felder können entsprechend den verfügbaren Informationen ergänzt werden.

Schritt 2: Buchungsanfrage an HeimV übermitteln

Die Vermittlerplattform sendet eine HTTP-POST-Anfrage an folgenden Endpunkt:

POST /{organisation}/api/v1/agent_bookings

Der Organisationsbezeichner wird im URL-Pfad übergeben.

Der Request Body muss ein JSON-Objekt mit dem Attribut agent_booking enthalten. Optional kann das Attribut booking_action mitgegeben werden.

Beispiel für eine Anfrage:
{
  "agent_booking": {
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
}


Schritt 3: Antwort von HeimV verarbeiten

HeimV prüft die übermittelten Angaben und verarbeitet die Buchungsanfrage.

Bei erfolgreicher Erstellung antwortet HeimV mit dem HTTP-Statuscode 201 Created. Die Antwort enthält das erstellte AgentBooking-Objekt einschließlich eines Tokens.

Die Vermittlerplattform muss den zurückgegebenen Token speichern. Dieser Token wird für alle nachfolgenden Änderungen an dieser Buchungsanfrage benötigt.

Die Antwort enthält unter anderem:
- token: Eindeutige geheime Kennung für den Zugriff auf die Buchungsanfrage.
- created_at: Zeitpunkt der Erstellung.
- updated_at: Zeitpunkt der letzten Aktualisierung.
- booking_agent_id: Interne ID des Vermittlers.
- begins_at und ends_at: Buchungszeitraum.
- booking_state: Aktueller Status der Buchungsanfrage.
Mögliche Fehlerantworten:
HTTP-Status	Bedeutung	Erforderliche Reaktion
400	Fehlerhaftes JSON-Format oder ungültiger Request-Aufbau.	Request korrigieren.
403	Vermittlercode ungültig oder nicht berechtigt.	Vermittlercode prüfen.
409	Gewünschter Zeitraum ist nicht mehr verfügbar.	Verfügbarkeit erneut prüfen und gegebenenfalls anderen Zeitraum wählen.
422	Anfrage ist unvollständig oder inhaltlich ungültig.	Fehlende oder ungültige Angaben korrigieren.
429	Zu viele offene Anfragen oder API-Aufrufe innerhalb des zulässigen Limits.	Angegebene Wartezeit berücksichtigen und Anfrage gegebenenfalls erneut senden.
4. Buchungsanfrage aktualisieren, bestätigen oder stornieren

Schritt 1: Bestehende Buchungsanfrage identifizieren

Um eine bereits erstellte Buchungsanfrage zu ändern, muss die Vermittlerplattform den bei der Erstellung erhaltenen Token verwenden.

Der Token wird als URL-Parameter übergeben:

PATCH /{organisation}/api/v1/agent_bookings/{token}

Die Vermittlerplattform muss sicherstellen, dass der richtige Token zur gewünschten Buchungsanfrage verwendet wird.

Schritt 2: Änderungen zusammenstellen

Die Aktualisierung erfolgt über einen HTTP-PATCH-Request.

Im Gegensatz zur Erstellung müssen bei einer Aktualisierung nicht sämtliche Felder erneut übermittelt werden. Das JSON-Objekt agent_booking darf nur die Felder enthalten, die geändert werden sollen.

Zusätzlich kann über booking_action eine bestimmte Aktion ausgelöst werden.

Es stehen folgende Aktionen zur Verfügung:
Aktion	Bedeutung
commit_booking_agent_request	Buchungsanfrage verbindlich bestätigen bzw. übermitteln.
cancel	Buchungsanfrage stornieren.
Beispiel für eine Aktualisierung:
{
  "agent_booking": {
    "tenant_email": "neue-adresse@example.com",
    "remarks": "Aktualisierte Informationen"
  }
}


Beispiel für eine Bestätigung:
{
  "agent_booking": {},
  "booking_action": "commit_booking_agent_request"
}


Beispiel für eine Stornierung:
{
  "agent_booking": {},
  "booking_action": "cancel"
}


Die Angabe agent_booking ist im Request verpflichtend. Auch wenn ausschließlich eine Aktion ausgeführt werden soll, muss das Objekt vorhanden sein.

Schritt 3: Aktualisierung an HeimV übermitteln

Die Vermittlerplattform sendet den PATCH-Request an den entsprechenden Endpunkt.

HeimV prüft den Token, die übermittelten Daten sowie gegebenenfalls die angegebene Aktion.

Schritt 4: Antwort verarbeiten

Bei erfolgreicher Verarbeitung antwortet HeimV mit HTTP 200 OK und liefert das aktualisierte AgentBooking-Objekt zurück.

Die Vermittlerplattform sollte die zurückgegebenen Informationen übernehmen und ihren lokalen Datenbestand aktualisieren.

Insbesondere sind folgende Felder relevant:
- booking_state
- committed_request
- accepted_request
- updated_at
- deadline
Mögliche Fehlerantworten:
HTTP-Status	Bedeutung	Erforderliche Reaktion
400	Request ist syntaktisch fehlerhaft.	Request-Aufbau korrigieren.
403	Vermittlercode oder Aktion ist ungültig.	Berechtigung und Aktion prüfen.
404	Buchungsanfrage oder Organisation wurde nicht gefunden.	Token und Organisationsbezeichner prüfen.
409	Gewünschter Zeitraum ist nicht mehr verfügbar.	Verfügbarkeit erneut prüfen.
422	Übermittelte Daten oder Aktion sind unvollständig bzw. ungültig.	Request korrigieren.
429	API-Aufruflimit wurde überschritten.	Retry-After beachten.
5. Statusänderungen über Callback empfangen

Schritt 1: Callback-Nachricht empfangen

Sobald sich der Status einer Buchungsanfrage in HeimV ändert, sendet HeimV eine HTTP-POST-Anfrage an die konfigurierte Callback-URL der Vermittlerplattform.

Der Callback enthält ein JSON-Objekt vom Typ AgentBookingEvent.

Die Nachricht besteht aus folgenden Pflichtfeldern:
Feld	Beschreibung
event_id	Eindeutige Ereignis-ID im UUID-Format. Dient zur Erkennung mehrfach zugestellter Ereignisse.
occurred_at	Zeitpunkt, zu dem die Statusänderung eingetreten ist.
booking_state	Neuer Status der Buchungsanfrage.
agent_booking	Vollständiges Buchungsobjekt mit den zugehörigen Informationen.
Schritt 2: Ereignis identifizieren und verarbeiten

Die Vermittlerplattform muss zunächst die event_id prüfen.

Da HeimV eine Zustellung mit mindestens einmaliger Übermittlung (At-least-once delivery) garantiert, kann dasselbe Ereignis mehrfach zugestellt werden.

Die Vermittlerplattform muss deshalb bereits verarbeitete Ereignisse anhand ihrer event_id erkennen und darf diese nicht erneut fachlich verarbeiten.

Zusätzlich können Ereignisse in einer anderen Reihenfolge eintreffen als sie ursprünglich in HeimV ausgelöst wurden. Die Vermittlerplattform muss daher den Ereigniszeitpunkt occurred_at und die zugehörigen Buchungsinformationen bei der Verarbeitung berücksichtigen.

Schritt 3: Buchungsstatus aktualisieren

Für die Verarbeitung sind folgende Statuswerte definiert:
Status	Bedeutung
open_request	Buchungsanfrage ist offen.
declined_request	Buchungsanfrage wurde abgelehnt.
expired_request	Buchungsanfrage ist abgelaufen.
cancelled_request	Buchungsanfrage wurde storniert.
booking_agent_request	Buchungsanfrage befindet sich im Vermittlerprozess.
awaiting_tenant	Rückmeldung des Mieters wird erwartet.
Die Vermittlerplattform muss den empfangenen Status dem entsprechenden Buchungsvorgang zuordnen und den eigenen Datenbestand aktualisieren.

Schritt 4: Callback bestätigen

Nach erfolgreicher Annahme und Verarbeitung des Ereignisses antwortet die Vermittlerplattform mit einem beliebigen HTTP-Statuscode aus dem Bereich 2XX.

Damit bestätigt sie HeimV den erfolgreichen Empfang des Ereignisses.

Kann HeimV keine erfolgreiche Bestätigung feststellen, kann es den Callback erneut senden. Bei einer Wiederholung kann dieselbe event_id verwendet werden.

Die Vermittlerplattform muss daher eine idempotente Verarbeitung sicherstellen. Ein bereits verarbeitetes Ereignis darf durch eine erneute Zustellung keine doppelte fachliche Verarbeitung auslösen.

6. Umgang mit Fehlern und Wiederholungen

Bei der Kommunikation mit HeimV müssen die HTTP-Statuscodes ausgewertet werden.

Für die Verarbeitung von API-Fehlern wird ein einheitliches Fehlerobjekt verwendet.

Dieses enthält folgende Felder:
Feld	Beschreibung
code	Maschinenlesbarer Fehlercode.
error	Beschreibung des aufgetretenen Fehlers.
details	Optionale Detailinformationen zu einzelnen Feldern.
retry_after	Optionale Wartezeit in Sekunden bis zum nächsten zulässigen Versuch.
Bei einer Überschreitung des API-Limits liefert HeimV zusätzlich den HTTP-Header Retry-After.

Die Vermittlerplattform muss diesen Wert berücksichtigen und darf den nächsten Versuch nicht vor Ablauf der angegebenen Wartezeit durchführen.

Bei fachlichen Fehlern, beispielsweise einem nicht verfügbaren Buchungszeitraum, muss zunächst die Ursache behoben werden. Ein unveränderter erneuter Request führt in diesem Fall nicht automatisch zum Erfolg.

7. Zusammenfassung des Prozessablaufs

Der vollständige Kommunikationsablauf zwischen Vermittlerplattform und HeimV sieht wie folgt aus:
1. Die Vermittlerplattform stellt die Buchungsdaten zusammen.
2. Die Vermittlerplattform sendet einen POST-Request zur Erstellung der Buchungsanfrage.
3. HeimV validiert die Anfrage und erstellt bei erfolgreicher Prüfung eine Buchungsanfrage.
4. HeimV liefert das Buchungsobjekt und einen Token zurück.
5. Die Vermittlerplattform speichert den Token.
6. Bei Änderungen sendet die Vermittlerplattform einen PATCH-Request mit den zu aktualisierenden Feldern oder einer Buchungsaktion.
7. HeimV verarbeitet die Änderung und liefert das aktualisierte Buchungsobjekt zurück.
8. Bei einer Statusänderung sendet HeimV einen Callback an die Vermittlerplattform.
9. Die Vermittlerplattform prüft die Ereignis-ID, verarbeitet den Status und aktualisiert ihren Datenbestand.
10. Die Vermittlerplattform bestätigt den Callback mit einem HTTP-Statuscode aus dem Bereich 2XX.
8. Technische Hinweise und verbindliche Anforderungen

Für eine korrekte Implementierung sind folgende Punkte besonders zu beachten:
- Der Organisationsbezeichner muss bei jedem API-Aufruf im URL-Pfad angegeben werden.
- Der Vermittlercode muss bei der Erstellung einer Buchungsanfrage mitgegeben werden.
- Für die Erstellung sind booking_agent_code, begins_at und ends_at Pflichtfelder.
- Für Änderungen und Aktionen muss der zuvor erhaltene Token verwendet werden.
- PATCH-Requests müssen immer das Objekt agent_booking enthalten. Einzelne Felder innerhalb dieses Objekts dürfen ausgelassen werden.
- Für die Bestätigung und Stornierung sind ausschließlich die definierten Werte von booking_action zulässig.
- Der Token ist als geheime Kennung zu behandeln und entsprechend zu schützen.
- Callback-Ereignisse müssen anhand der event_id dedupliziert werden.
- Die Verarbeitung muss auch mit mehrfach zugestellten und zeitlich ungeordnet eintreffenden Callback-Ereignissen umgehen können.
- Ein Callback gilt erst mit einer erfolgreichen HTTP-2XX-Antwort als bestätigt.
- Bei API-Limitüberschreitungen müssen die von HeimV gelieferten Wartezeiten berücksichtigt werden.
9. Abgrenzung und offene Spezifikationspunkte

Die OpenAPI-Spezifikation definiert die Datenstrukturen und Kommunikationsverträge. Einige fachliche Verhaltensweisen sind darin nicht näher beschrieben und müssen bei Bedarf separat festgelegt werden:
- Welche konkreten Statusübergänge zwischen den definierten booking_state-Werten zulässig sind.
- Ob eine Bestätigung mittels commit_booking_agent_request unmittelbar eine verbindliche Buchung auslöst oder zunächst einen weiteren Bearbeitungsschritt startet.
- Welche Felder bei einer Aktualisierung fachlich geändert werden dürfen.
- Wie lange ein Token gültig bleibt.
- Wie lange eine Buchungsanfrage offen bleiben darf und wie deadline angewendet wird.
- Wie die Callback-Wiederholungen zeitlich gesteuert und begrenzt werden.
- Wie die Vermittlerplattform bei widersprüchlichen oder verspätet eintreffenden Statusereignissen den maßgeblichen Zustand bestimmt.
Diese Punkte sollten vor der produktiven Implementierung zwischen den beteiligten Systemverantwortlichen abgestimmt werden.