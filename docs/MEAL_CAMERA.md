# Meal camera

The bolus calculator's camera (`lib/src/injection/meal_camera_page.dart`). A tap
on the shutter takes one photo; holding it records up to 5 s of video. Either
goes to the api's estimate (`insulink-api/docs/MEAL_PHOTO_ESTIMATE.md`), which
runs three estimates and keeps the median.

## Holding the shutter: a recording armed in advance

CameraX (`camera_android_camerax`) binds video to the camera session only when
a recording starts, and unbinds it when one stops. Both rebuild the session, so
the live picture froze for a second or more on every hold and again on every
release. `MealClip` therefore starts a recording as soon as the camera opens
(before the picture shows) and pauses it at once. A hold only resumes it and a
release only pauses it; neither touches the session. The stop, with its rebuild,
and the arming of the next clip run while the analysis overlay covers the live
picture.

The arming records a few frames before the pause; the loop shows them as a
brief flicker at its start. Seeking past them on every loop raced the player's
own end handling. The recording is not persistent, so closing the camera ends
an armed one, and `MealClip.close` stops it and deletes its file first.

## Stills, not video frames

The estimate gets up to ten stills taken with the photo capture while the
shutter is held, one every 500 ms, the first at once; a release before the
first still takes one then. They are full camera JPEGs, so a hold that would
pass the API's 11 MB for all photos drops every second still until it fits
(`MealStillBudget`). They used to be read back
from the video with `fc_native_video_thumbnail`, which asks Android for the
nearest **sync frame** (`OPTION_CLOSEST_SYNC`). CameraX writes about one
keyframe a second, so five frames from a two-second clip were mostly copies of
the same two. The photo capture runs beside the paused or running recording
without a rebuild, and its stills are sharp where a video frame is blurred and
compressed.

## While the estimate runs

The photos go out as taken. The request is gzipped (`UploadPacking`) when the
server offers it, which takes about 24 % off the upload: what base64 adds, not
the images.

The video loops silently where the live picture was, under the scan line; the
food outlines only appear over a single photo, as they would not follow the
moving plate. The loop runs forward only: the player cannot play backwards.

The phone ticks with the scan line (`MealScanHaptics`): a light click at each of
six marks, bunched where the line runs fast, and a firmer bump at each turn.
Reduced motion stops the line and the ticks with it.

When the answer is in, found meal or not, the phone vibrates: two short
buzzes and a long one (`MealDoneHaptics`), since the estimate can take two
minutes and nobody watches the scan line that long. It goes through the native
`VibrationPlugin` and the `VIBRATE` permission, not through `HapticFeedback`:
that is touch feedback on the focused window, too faint to notice and silent
as soon as the app is in the background. A called-off estimate stays silent.
