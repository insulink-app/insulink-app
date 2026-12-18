# G7 fingerstick calibration

> Not a medical device. The G7 is factory calibrated and works without this.
> A calibration changes every value the sensor reports afterwards, and it stays
> in the sensor: whether to calibrate is the user's decision.

The sensor page lets a Dexcom G7 user enter a fingerstick value. The app hands it
to the sensor with the `0x34` calibrate command and follows what the sensor does
with it. Frame, reply bytes and sources are in `docs/PROTOCOL.md`
("Calibration"); this file is the flow around them.

## The window problem

The G7 connects for about a second every five minutes, delivers its reading and
backfill, and drops the link. A value entered between two readings therefore has
to wait for the next connect, and has to go out inside that connect's short
window. The read pipeline runs in the service isolate; the page runs in the UI
isolate. So:

1. The page writes the entry to `CalibrationStore`: one slot in secure storage
   (`g7.calibration`), holding the sensor key, the value in mg/dL, the time it
   was entered, a stage, and later the sensor's answer. Both isolates read it
   straight from storage, not through `CgmStore`'s per-isolate cache, so no
   message to the service is needed and a service restart loses nothing.
2. On every G7 connect, `G7CalibrationSender.prepare` starts reading the slot
   right after auth, so it is in hand when the glucose reply arrives.
3. After the EGV reply (`connection.dart` `_offerCalibration`), and again when
   the fresh `0x32` state of this connect arrives, `offer` asks
   `CalibrationGate` what to do. It sends at most once per connect.
4. The 4-byte `0x34` reply is recorded in the slot, and `0x32` is requested once
   more while the link is still up, so the page can follow the processing.

The fingerstick time is the moment of entry. It goes out on the sensor clock:
`egv.secsSinceStart − (EGV received − entered)`, the same arithmetic as
G7SensorKit's `calibration.date − activationDate`. The EGV's own message time
is used, not the stored session start, which is only anchored to within two
minutes.

## When it is sent (`CalibrationGate`)

In this order:

| Condition | Outcome |
|---|---|
| entered more than 5 min ago | dropped, stage `expired` (the meter value no longer describes the glucose the sensor measures; G7SensorKit and xDrip4iOS use the same limit) |
| the sensor says calibrations are not permitted | not sent, stage `rejected` (`not_permitted`) |
| the time would lie in the future, or before the session start | not sent, stage `rejected` |
| no `0x32` state known yet, or the sensor is still processing a calibration (byte 13 = 2) | wait, re-checked when this connect's `0x32` arrives |
| already sent twice | wait until it expires |
| otherwise | send |

No retry loop. One send per connect; a second one only on a later connect, and
only because the first got no reply (link dropped). If that second send is
answered "duplicate" or "already entered", the first one did arrive and only its
reply was lost, so it counts as accepted. A failed write is logged and spends
the attempt.

Only the sensor whose key the entry carries sends it: with several sensors held
(`docs/MULTI_SENSOR.md`) the others ignore it. The page only offers it for the
primary.

## What the page shows

`SensorCalibrationRow` is the first row of the sensor actions, next to ending
the session and stopping the sensor, G7 only
(hidden for the Libre 3). Its subtitle is the status; `CalibrationProgress`
derives it from the stored stage and the sensor's latest `0x32`:

| Phase | From |
|---|---|
| waiting for the sensor | stage `waiting`, entered under 5 min ago |
| accepted | stage `accepted`, sensor not yet processing |
| processing | stage `accepted`, byte 13 = 2 (about ten minutes) |
| done | byte 13 = 3 or 4, and the sensor's last calibration is this value at this time (±60 s); right after an acceptance it can still report the previous one |
| rejected, with the reason | stage `rejected` |
| not sent, too old | stage `expired`, or still `waiting` past 5 min because no connect came (the service only writes `expired` on a connect) |

The row is dimmed with a one-line reason when the sensor does not permit
calibration, or while it is processing one. Once finished, an X takes the status
off; while waiting, the row stays shut, so there is always one entry at a time.

The sheet takes the value in the user's unit (mmol/L is converted to whole
mg/dL), accepts 40 to 400 mg/dL like the sensor, warns that the calibration is
permanent and wants a steady glucose and a fresh fingerstick, and asks for the
`sensor` fingerprint gate, the same one as forgetting the sensor
(`docs/BIOMETRICS.md`): both change the sensor for good.

## Not verified on our hardware

The frame, reply and timing are ported from G7SensorKit `dev`, where they were
tested on real sensors (2026-09). They have not yet been run on a sensor through
this app. Things to watch in the log on the first on-device run:
`calibration: sending (attempt 1)`, then `calibration accepted (result 0|1,
detail 0)` in the same connect, and `0x32` byte 13 moving 2 → 3/4 over the next
two readings.
