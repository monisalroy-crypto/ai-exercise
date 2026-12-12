# Adding real exercise videos

The app shows a real video for an exercise when one is added, and falls back to the drawn
outline animation when there isn't one. People can switch between the two on the exercise screen.

## What to send

| | |
|---|---|
| Format | MP4, H.264 video. No sound needed (videos play muted). |
| Length | 4 to 12 seconds, showing 1 to 3 clean reps. It loops. |
| Size | 720p or smaller (1280 x 720 or 720 x 720). Under 3 MB each, ideally about 1 MB. |
| Angle | Side view, like the animations, unless front view shows the move better. Whole body in frame. |
| Look | Plain, uncluttered background, good light, fitted clothes so joints are visible. |
| Start and end | Start and end in the same position so the loop is smooth. |
| Rights | Your own footage, or footage you have written permission to use in a free app. No music. |

Keep the total small: every video makes the app download bigger. 40 videos of 1 MB each is
about 40 MB.

To shrink a video on a computer (free tool ffmpeg):

```
ffmpeg -i original.mov -vf "scale=-2:720" -c:v libx264 -crf 28 -preset slow -an -movflags +faststart squat.mp4
```

## How to add them

1. Name each file after the exercise id from the table below, for example `squat.mp4`.
2. Put the files in the `assets/videos/` folder of the repository (or send them to Claude to add).
3. Push to `main`. The next build includes them automatically. Nothing else to change.

Exercises without a video keep their animation.

## Exercise ids

| File name | Exercise |
|---|---|
| `wall_pushup.mp4` | Wall push-up |
| `knee_pushup.mp4` | Knee push-up |
| `pushup.mp4` | Push-up |
| `sit_to_stand.mp4` | Sit to stand |
| `squat.mp4` | Bodyweight squat |
| `wall_sit.mp4` | Wall sit |
| `lunge.mp4` | Reverse lunge |
| `glute_bridge.mp4` | Glute bridge |
| `plank.mp4` | Plank |
| `bird_dog.mp4` | Bird dog |
| `calf_raise.mp4` | Calf raise |
| `band_row.mp4` | Band row |
| `db_shoulder_press.mp4` | Dumbbell shoulder press |
| `goblet_squat.mp4` | Goblet squat |
| `db_rdl.mp4` | Dumbbell Romanian deadlift |
| `db_row.mp4` | One-arm dumbbell row |
| `step_up.mp4` | Step-up |
| `dead_hang.mp4` | Dead hang |
| `band_pull_apart.mp4` | Band pull-apart |
| `jump_rope.mp4` | Skipping |
| `march.mp4` | Marching on the spot |
| `step_touch.mp4` | Side step-touch |
| `jumping_jacks.mp4` | Jumping jacks |
| `high_knees.mp4` | High knees |
| `single_leg_stand.mp4` | Single-leg stand (supported) |
| `heel_toe_walk.mp4` | Heel-to-toe walk |
| `side_leg_raise.mp4` | Standing side leg raise |
| `quad_set.mp4` | Quad set |
| `straight_leg_raise.mp4` | Straight leg raise |
| `heel_slide.mp4` | Heel slide |
| `clamshell.mp4` | Clamshell |
| `pelvic_tilt.mp4` | Pelvic tilt |
| `cat_cow.mp4` | Cat-cow |
| `knee_to_chest.mp4` | Knee to chest stretch |
| `pendulum.mp4` | Shoulder pendulum |
| `scap_squeeze.mp4` | Shoulder blade squeeze |
| `shoulder_raise.mp4` | Front arm raise |
| `chin_tuck.mp4` | Chin tuck |
| `neck_rotation.mp4` | Neck rotation |
| `ankle_circles.mp4` | Ankle circles |
| `ankle_alphabet.mp4` | Ankle alphabet |
| `wrist_flex_stretch.mp4` | Wrist flexor stretch |
| `wrist_circles.mp4` | Wrist circles |
| `hamstring_stretch.mp4` | Seated hamstring stretch |
| `hip_flexor_stretch.mp4` | Standing hip flexor stretch |
| `chest_stretch.mp4` | Doorway chest stretch |
| `childs_pose.mp4` | Child's pose |
| `calf_stretch.mp4` | Wall calf stretch |
| `seated_march.mp4` | Seated march |
| `seated_punches.mp4` | Seated punches |
| `seated_knee_extension.mp4` | Seated knee extension |
| `seated_heel_toe_raise.mp4` | Seated heel and toe raise |
| `seated_arm_press.mp4` | Seated arm press |
| `seated_row_squeeze.mp4` | Seated row squeeze |
| `seated_twist.mp4` | Seated gentle twist |
| `seated_side_stretch.mp4` | Seated side stretch |
| `mini_squat.mp4` | Mini squat |
| `band_side_step.mp4` | Band side steps |
| `core_brace.mp4` | Tummy brace |
| `brace_march.mp4` | Tummy brace with leg lifts |
| `prone_press_up.mp4` | Lying back extension |
| `prone_quad_stretch.mp4` | Lying thigh stretch |
| `supine_hamstring_stretch.mp4` | Lying hamstring stretch |
| `it_band_stretch.mp4` | Lying outer thigh stretch |
| `sciatic_glide.mp4` | Seated nerve glide |
| `heel_drop.mp4` | Slow heel lowering |
| `band_external_rotation.mp4` | Band shoulder turn-out |
| `band_internal_rotation.mp4` | Band shoulder turn-in |
| `band_diagonal.mp4` | Band diagonal lift |
| `prone_t_raise.mp4` | Lying T arm lift |
| `prone_y_raise.mp4` | Lying Y arm lift |
| `wall_slide.mp4` | Wall arm slide |
| `wall_finger_walk.mp4` | Wall finger walk |
| `cross_body_stretch.mp4` | Across-the-chest shoulder stretch |
| `sleeper_stretch.mp4` | Side-lying shoulder stretch |
| `tendon_glides.mp4` | Finger tendon glides |
| `thumb_touches.mp4` | Thumb to finger touches |
| `wrist_extension_lift.mp4` | Wrist lift with light weight |
| `db_curl.mp4` | Dumbbell biceps curl |
| `db_hammer_curl.mp4` | Hammer curl |
| `chair_dip.mp4` | Chair dip |
| `db_overhead_triceps.mp4` | Overhead triceps extension |
| `db_lateral_raise.mp4` | Side arm raise |
| `db_floor_press.mp4` | Floor chest press |
| `side_plank.mp4` | Side plank |
| `dead_bug.mp4` | Dead bug |
| `superman.mp4` | Back raise (superman) |
| `reverse_lunge.mp4` | Reverse lunge |
| `split_squat.mp4` | Split squat |
| `sumo_squat.mp4` | Wide squat |
| `glute_kickback.mp4` | Kneeling leg kickback |
| `mountain_climber.mp4` | Mountain climbers |
| `pull_up.mp4` | Pull-up |
| `kb_swing.mp4` | Kettlebell swing |
| `band_face_pull.mp4` | Band face pull |
| `farmer_carry.mp4` | Farmer carry |
| `standing_quad_stretch.mp4` | Standing thigh stretch |
| `figure4_stretch.mp4` | Seated figure-4 hip stretch |
| `butterfly_stretch.mp4` | Butterfly stretch |
| `triceps_stretch.mp4` | Overhead arm stretch |
| `ankle_pumps.mp4` | Ankle pumps |
| `short_arc_quad.mp4` | Short arc knee straightening |
| `band_knee_extension.mp4` | Band knee lock-out |
| `standing_hip_abduction.mp4` | Standing side leg lift |
| `standing_hip_extension.mp4` | Standing back leg lift |
| `seated_hamstring_curl.mp4` | Seated band knee bend |
| `towel_scrunch.mp4` | Towel toe scrunches |
| `grip_squeeze.mp4` | Grip squeeze |
| `wrist_curl.mp4` | Wrist curl with light weight |
| `shoulder_shrug.mp4` | Shoulder shrugs and rolls |
| `stick_shoulder_raise.mp4` | Stick-assisted arm raise |
| `wall_plus.mp4` | Wall push-up plus |
| `neck_isometric.mp4` | Neck press holds |
| `standing_hip_flexion.mp4` | Standing knee lift |
| `knee_rolls.mp4` | Knee rolls |
| `standing_back_bend.mp4` | Standing back bend |
| `bear_plank.mp4` | Bear hold |
| `bridge_march.mp4` | Bridge with marching |
| `knee_squeeze.mp4` | Pillow squeeze |
| `heel_walk.mp4` | Heel walk |
| `band_eversion.mp4` | Band ankle turn-out |
| `bent_knee_calf_raise.mp4` | Bent-knee calf raise |
| `finger_lifts.mp4` | Finger lifts |
| `forearm_turns.mp4` | Forearm turns |
| `seated_palm_press.mp4` | Seated palm press |
| `seated_knee_pushout.mp4` | Seated knee push-outs |
| `db_fly.mp4` | Floor chest fly |
| `db_pullover.mp4` | Floor pullover |
| `db_squeeze_press.mp4` | Squeeze press |
| `band_chest_press.mp4` | Band chest press |
| `band_chest_fly.mp4` | Band chest hug |
| `band_pushup.mp4` | Band push-up |
| `db_reverse_fly.mp4` | Bent-over reverse fly |
| `db_front_raise.mp4` | Front arm raise |
| `band_curl.mp4` | Band biceps curl |
| `band_triceps_extension.mp4` | Band overhead triceps stretch-press |
| `db_side_bend.mp4` | Side bend with weight |
| `db_suitcase_carry.mp4` | One-sided carry |
| `db_dead_bug.mp4` | Weighted dead bug |
| `band_pallof_press.mp4` | Band anti-twist press |
| `band_woodchop.mp4` | Band woodchop |
| `band_dead_bug.mp4` | Band dead bug |
| `db_hip_bridge.mp4` | Weighted glute bridge |
| `db_split_squat.mp4` | Split squat with weights |
| `db_calf_raise.mp4` | Calf raise with weights |
| `db_sumo_squat.mp4` | Wide squat with weight |
| `band_glute_bridge.mp4` | Band glute bridge |
| `band_clamshell.mp4` | Band clamshell |
| `band_kickback.mp4` | Band leg kickback |
| `chin_up.mp4` | Chin-up |
| `scap_pull_up.mp4` | Shoulder-blade pull |
| `negative_pull_up.mp4` | Slow lowering pull-up |
| `hanging_knee_raise.mp4` | Hanging knee raise |
| `hanging_leg_raise.mp4` | Hanging straight-leg raise |
| `hanging_side_knee_raise.mp4` | Hanging side knee raise |
| `incline_pushup.mp4` | Step push-up (hands up) |
| `decline_pushup.mp4` | Feet-up push-up |
| `step_dip.mp4` | Step dip |
| `step_down.mp4` | Slow step-down |
| `bulgarian_split_squat.mp4` | Back-foot-up split squat |
| `elevated_bridge.mp4` | Feet-up glute bridge |
| `rope_alt_step.mp4` | Skipping, alternate feet |
| `rope_side_swing.mp4` | Rope side swings |
| `rope_high_knee.mp4` | Skipping with high knees |
| `prone_swimmers.mp4` | Lying swimmers |
| `single_leg_bridge.mp4` | Single-leg bridge |
| `seated_db_chest_press.mp4` | Seated chest press with light weights |
| `db_renegade_row.mp4` | Plank row |
| `seated_db_row.mp4` | Seated row with light weights |
| `seated_db_press.mp4` | Seated shoulder press with light weights |
| `db_push_press.mp4` | Push press |
| `db_curl_press.mp4` | Curl to press |
| `db_sit_to_stand.mp4` | Sit to stand holding a weight |
| `band_single_arm_press.mp4` | Band single-arm press |
| `band_deadlift.mp4` | Band deadlift |
| `band_triceps_pushdown.mp4` | Band triceps press-down |
| `band_seated_pallof.mp4` | Seated band anti-twist hold |
| `band_squat.mp4` | Band squat |
| `bar_assisted_hang.mp4` | Supported hang |
| `band_assisted_pull_up.mp4` | Band-assisted pull-up |
| `bar_supported_knee_lift.mp4` | Supported knee lift |
| `bar_single_knee_lift.mp4` | Hanging single knee lift |
| `step_tap.mp4` | Step taps |
| `low_step_up.mp4` | Low step-up |
| `incline_plank.mp4` | Hands-up plank |
| `step_mountain_climber.mp4` | Hands-up mountain climbers |
| `decline_plank.mp4` | Feet-up plank |
| `rope_step_over.mp4` | Rope step-overs |
| `rope_side_swing_step.mp4` | Rope swing and step |
| `seated_band_leg_press.mp4` | Seated band leg press |
| `seated_leg_raise.mp4` | Seated straight leg raise |
| `seated_knee_tuck.mp4` | Seated knee tuck |
| `seated_lean_back.mp4` | Seated lean-back hold |
| `seated_elbow_to_knee.mp4` | Seated elbow to knee |
| `seated_bottle_twist.mp4` | Seated twist with a bottle |
| `seated_jacks.mp4` | Seated jumping jacks |
| `seated_uppercuts.mp4` | Seated uppercuts |
| `seated_fast_feet.mp4` | Seated fast feet |
| `seated_arm_circles.mp4` | Seated arm circles |
| `seated_chest_opener.mp4` | Seated chest opener |
| `seated_neck_side_stretch.mp4` | Seated neck side stretch |
| `seated_forward_reach.mp4` | Seated forward reach |
| `seated_cat_cow.mp4` | Seated cat-cow |
| `seated_db_curl.mp4` | Seated biceps curl |
| `seated_overhead_triceps.mp4` | Seated overhead triceps press |
| `seated_lateral_raise.mp4` | Seated side arm raise |
| `seated_front_raise.mp4` | Seated front arm raise |
| `seated_band_pull_apart.mp4` | Seated band pull-apart |
