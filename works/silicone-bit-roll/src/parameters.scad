specs=[[6.35,50,19,15]];
target="layout";
$fn=48;e=.01;
panel_t=1.5;hinge_t=0.8;finger_gap=.5;clip_wall=1.8;mouth_ratio=.88;
edge=3.4;wall=1.8;segment_nom=8;tooth_gap=.25;tooth_base=2;snap_extra=.22;root_relief=.38;toe_clear=.35;tail_inset=3;
offset_frac=0;hinge_mode="compact";fold_angle=180;mold_wall=3;mold_floor=3;insert_clearance=.2;rail_h=4;
bits=[for(s=specs,k=[1:s[3]]) [s[0],s[1],s[2]]];
min_af=min([for(s=specs)s[0]]);
normal_top=max([for(b=bits)if(b[0]<=min_af+.5) panel_t+finger_gap+b[0]/cos(30)]);
large_top=max(concat([0],[for(b=bits)if(b[0]>min_af+.5)panel_t+finger_gap+b[0]/cos(30)]));
closed_t=ceil(max(2*normal_top-.2,large_top+panel_t+.6)*2)/2;
function escape(g)=specs[g][0]>min_af+.5;
function gb(g)=[specs[g][0],specs[g][1],specs[g][2]];
function nblock(g)=ceil(specs[g][3]/2);
function extra_before(g)=g==0?0:extra_before(g-1)+specs[g-1][3]%2;
function count_panel(g,p)=floor(specs[g][3]/2)+(specs[g][3]%2==1 && extra_before(g)%2==p?1:0);
A=[for(g=[0:len(specs)-1])if(count_panel(g,0)>0)for(k=[0:count_panel(g,0)-1])[specs[g][0],specs[g][1],specs[g][2],g,k]];
B=[for(g=[0:len(specs)-1])if(count_panel(g,1)>0)for(k=[0:count_panel(g,1)-1])[specs[g][0],specs[g][1],specs[g][2],g,k]];
function row(p)=p==0?A:B;
function cd(b)=b[0]/cos(30);
function bd(b)=cd(b)-.1;
function mouth(b)=b[0]*mouth_ratio;
function cw(b)=bd(b)+2*clip_wall;
function cz(b)=panel_t+finger_gap+cd(b)/2;
function ch(b)=cz(b)+sqrt(pow(bd(b)/2,2)-pow(mouth(b)/2,2))+.7;
function step(a,b)=(bd(a)+bd(b))/2+clip_wall;
function gp(g)=escape(g)?cw(gb(g))+.8:step(gb(g),gb(g))/2;
function block_span(g)=cw(gb(g))+(nblock(g)-1)*gp(g);
function block_start(g)=g==0?0:block_start(g-1)+block_span(g-1)+1.2;
function yy(p,i)=let(b=row(p)[i],g=b[3],k=b[4]) edge+block_start(g)+cw(b)/2+k*gp(g);
function depth(p)=edge+block_start(len(specs)-1)+block_span(len(specs)-1)+edge;
W=2*max([for(b=bits)b[1]])+2*tail_inset+1;
D=max(depth(0),depth(1));
// Shift the hinge anchor up to the back wall near the closed midplane.
// Short leaf bends at fixed 2mm neutral radius rather than at half box thickness.
R=hinge_mode=="standard"?2:1.5;L=PI*R;Y=2*D+L;
anchor_z=closed_t/2-R;
rim_top=closed_t/2-.22;
// Two round press studs outside the front edge. Hole axis Y.
latch_out=2.25; // tab outer skin
latch_y_gap=.55;
latch_t=1.7;
// Derive the press-stud from available rim height; preserve the
// head:hole:neck proportions for thin custom presets.
snap_head_d=min(4.8,closed_t/2-panel_t-.2);
snap_hole_d=snap_head_d/1.2;
snap_neck_d=snap_hole_d*.9;
snap_leadin=snap_hole_d*.1375;
snap_neck_h=latch_out+.2;
snap_head_h=snap_head_d/4.8;
snap_center_z=closed_t/2+snap_head_d/2+.1;
snap_root_fillet=snap_hole_d*.0875;
pin_channel_d=snap_hole_d+snap_leadin+.2;
pin_bar_depth=3.2;
hinge_root_run=1.0;
hinge_root_extra=.5;

latch_margin=4.0;
pin_bar_gap=.05;
pin_bar_y0=-latch_margin-mold_wall-pin_bar_depth-pin_bar_gap;
hinge_side_inset=.35;
latch_w=max(10,snap_head_d+7.2);

tooth_h=closed_t-2*panel_t-2*tooth_base-toe_clear;
nx=max(3,round((W-2*wall)/segment_nom));
ny=max(3,round((D-wall)/segment_nom));
sx=(W-2*wall)/nx;sy=(D-wall)/ny;
max_h=max(snap_center_z+3.2,max([for(b=bits)ch(b)]));
pin_pull=0;
function slot_near(p,i)=(row(p)[i][4]+row(p)[i][3]+p)%2==0;
function slot_record(p,i)=[row(p)[i][0],row(p)[i][1],row(p)[i][2],cd(row(p)[i]),cw(row(p)[i]),yy(p,i),slot_near(p,i),escape(row(p)[i][3])];
