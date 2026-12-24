// List of [across flats mm, total length mm, grip length mm, count].
specs = [[6.35,50,19,15]];
mouth_ratio = 0.88;
clip_wall = 2.0;
web_t = 2.4;
finger_gap = 2.0;
lane_overlap = 18;
mold_wall = 3.0;
mold_bottom = 3.0;
insert_clearance = 0.20;
rail_h = 4.0;
strap_w = 14;
strap_t = 2.8;
strap_hole_d = 5;
stud_neck_d = 4.7;
stud_d = 7.2;
stud_neck_h = 3;
stud_head_h = 2;
strap_hole_margin = 7;
strap_hole_pitch = 10;
eps=0.01;
$fn=48;

bits = [for(s=specs, j=[1:s[3]]) [s[0],s[1],s[2]]];
bit_count=len(bits);
function corner_d(i)=bits[i][0]/cos(30);
function bore_d(i)=corner_d(i)-0.1;
function mouth(i)=bits[i][0]*mouth_ratio;
function clip_w(i)=bore_d(i)+2*clip_wall;
function center_z(i)=web_t+finger_gap+corner_d(i)/2;
function clip_h(i)=center_z(i)+bore_d(i)/2+0.25;
// Opposite-facing precision bits can be packed closer while the same-side
// pickup gaps remain twice the pitch. Keep extra clearance for larger bits.
function pitch(i)=ceil((corner_d(i)+max(2,min(3,bits[i][0]/2)))*2)/2;
// Odd total count has same-side end clips: provide extra seam working room.
edge_margin = bit_count%2==1 ? 2.5 : 1;
function clip_x(i)=i==0?clip_w(0)/2+edge_margin:clip_x(i-1)+(pitch(i-1)+pitch(i))/2;
body_x = clip_x(bit_count-1)+clip_w(bit_count-1)/2+edge_margin;
body_y = 2*max([for(b=bits)b[1]])-lane_overlap;
max_h=max([for(i=[0:bit_count-1])clip_h(i)]);
stud_x=max(5.5,clip_x(0));
stud_y=body_y/2;
stud_height=stud_neck_h+stud_head_h;
mold_floor=stud_height+mold_bottom;
// One complete single-layer roll with a 1mm seam. The narrow strap wraps
// from the final edge onto the back-side mushroom stud near the first edge.
roll_seam_gap=3.0;
roll_trial_radius=(body_x+roll_seam_gap)/(2*PI);
strap_radius=roll_trial_radius+web_t/2+strap_t/2+0.05;
// At seam the strap rises smoothly from its cast flat neutral plane onto
// the outside of the roll. Include that genuine extra curved path length.
strap_root_radius=roll_trial_radius+(web_t-strap_t)/2;
strap_ramp_steps=16;
strap_ramp_angle=roll_seam_gap/roll_trial_radius;
function add_values(v,i=0)=i==len(v)?0:v[i]+add_values(v,i+1);
function ramp_r(i)=strap_root_radius+(strap_radius-strap_root_radius)*i/strap_ramp_steps;
strap_ramp_len=add_values([for(i=[0:strap_ramp_steps-1])
 sqrt(pow(ramp_r(i),2)+pow(ramp_r(i+1),2)-2*ramp_r(i)*ramp_r(i+1)*cos(strap_ramp_angle*180/PI/strap_ramp_steps))]);
buckle_target_distance=strap_ramp_len+strap_radius*stud_x/roll_trial_radius;
buckle_design_stretch=1.03;
first_hole_center=buckle_target_distance/buckle_design_stretch;
strap_holes=4;
strap_length=first_hole_center+(strap_holes-1)*strap_hole_pitch+strap_hole_margin;
strap_y=(body_y-strap_w)/2;

insert_x=16;
insert_y=16;
insert_z=mold_floor;
