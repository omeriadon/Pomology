# Server — Swift + Vapor (APNs & Live Activities)

The push notification and Live Activity server for Pomology. It stores device tokens, Live Activity push-to-start tokens, and active Live Activity update tokens, and sends Apple event alerts and Live Activity updates through APNs (both sandbox and production environments simultaneously).

## Endpoints

| Method | Path | Auth | Purpose |
|---|---|---|---|
| `GET` | `/health` | public | Server status, APNs readiness, and registered token counts. |
| `GET` | `/privacy` | public | The privacy policy, linked from the app and App Store Connect. Its text is in `Sources/App/PrivacyPolicy.swift`. |
| `POST` | `/v1/devices/register` | public | Called by the Pomology app to register/update its APNs device token, Live Activity push-to-start token, and subscribed topics. |
| `DELETE` | `/v1/devices/:deviceId` | public | Removes a device registration. |
| `POST` | `/v1/activities/register` | public | Called by Pomology on iOS when a Live Activity starts or rotates its update token. |
| `GET` | `/v1/admin/stats` | bearer | Detailed counts by environment, platform, topic, and active event. |
| `POST` | `/v1/admin/events/notify` | bearer | Broadcasts an alert notification for a confirmed/reminder/live event. |
| `POST` | `/v1/admin/live-activities/start` | bearer | Remotely starts a Live Activity on all registered iOS devices via push-to-start. |
| `POST` | `/v1/admin/live-activities/update` | bearer | Sends a live update to all active Live Activities for an `eventId`. |
| `POST` | `/v1/admin/live-activities/end` | bearer | Ends all active Live Activities for an `eventId`. |

Admin endpoints require `Authorization: Bearer <POMOLOGY_ADMIN_TOKEN>`.

## Quick examples

### Broadcast a confirmed event notification
```bash
curl -X POST https://push.pomology.app/v1/admin/events/notify \
  -H "Authorization: Bearer $POMOLOGY_ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "eventId": "confirmed-2027-09-10",
    "topic": "event.confirmed",
    "title": "Apple Event Confirmed",
    "subtitle": "Glowtime",
    "body": "10 September at 3:00 am AEST. Tap to view countdown."
  }'
```

### Start a Live Activity remotely (push-to-start)
```bash
curl -X POST https://push.pomology.app/v1/admin/live-activities/start \
  -H "Authorization: Bearer $POMOLOGY_ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "eventId": "confirmed-2027-09-10",
    "title": "September Event",
    "eventName": "Glowtime",
    "format": "keynote",
    "startsAt": "2027-09-09T17:00:00Z",
    "alertTitle": "Apple Event is Live",
    "alertBody": "Follow along live in Pomology.",
    "contentState": {
      "phase": "live",
      "status": "Keynote starting now",
      "announcementCount": 0
    }
  }'
```

### Update a running Live Activity
```bash
curl -X POST https://push.pomology.app/v1/admin/live-activities/update \
  -H "Authorization: Bearer $POMOLOGY_ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "eventId": "confirmed-2027-09-10",
    "contentState": {
      "phase": "live",
      "status": "iPhone 19 Pro",
      "headline": "A21 Pro chip and redesigned camera system",
      "announcementCount": 2
    }
  }'
```

### End a running Live Activity
```bash
curl -X POST https://push.pomology.app/v1/admin/live-activities/end \
  -H "Authorization: Bearer $POMOLOGY_ADMIN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "eventId": "confirmed-2027-09-10",
    "contentState": {
      "phase": "ended",
      "status": "Event concluded",
      "headline": "4 new products announced",
      "announcementCount": 4
    }
  }'
```

## Environment variables

See [`ENVIRONMENT.md`](ENVIRONMENT.md) and [`.env.example`](.env.example).
