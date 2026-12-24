include <parameters.scad>
target="assembly";
assert(bit_count>=2 && bit_count<=80,"bit_count out of range");
for(s=specs) {
 assert(s[0]>=3 && s[0]<=12 && s[3]>=1 && s[3]==floor(s[3]),"invalid bit_af/count");
 assert(s[2]>=8 && s[2]<=s[1]-8 && s[1]<=100,"invalid lengths");
 assert(body_y>=2*s[2]+s[0]/cos(30),"opposing tips/grips overlap");
}

module body_outline(z0,h,pad=0){
    translate([-pad,-pad,z0]) cube([body_x+2*pad,body_y+2*pad,h]);
    translate([body_x-eps,strap_y-pad,z0]) cube([strap_length+pad+eps,strap_w+2*pad,h]);
}
function clip_y(i)=i%2==0?0:body_y-bits[i][2];
module clip_block(i) {
    translate([clip_x(i)-clip_w(i)/2,clip_y(i),web_t-eps]) cube([clip_w(i),bits[i][2],clip_h(i)-web_t+eps]);
}
module clip_core(i, y_margin=0, extra_z=0) {
    x=clip_x(i); y=clip_y(i)+y_margin;
    translate([x,y,center_z(i)]) rotate([-90,0,0]) cylinder(d=bore_d(i),h=bits[i][2]-2*y_margin);
    translate([x-mouth(i)/2,y,center_z(i)]) cube([mouth(i),bits[i][2]-2*y_margin,clip_h(i)-center_z(i)+extra_z]);
}
module stud() {
    translate([stud_x,stud_y,eps]) rotate([180,0,0]) {
      cylinder(d=stud_neck_d,h=stud_neck_h+eps);
      translate([0,0,stud_neck_h]) cylinder(d1=stud_d,d2=stud_d-1,h=stud_head_h+eps);
    }
}
module strap_hole(i,z0,h){
    translate([body_x+first_hole_center+i*strap_hole_pitch,body_y/2,z0])
      cylinder(d=strap_hole_d,h=h);
}
module cast_blank() {
    union(){
        cube([body_x,body_y,web_t]);
        for(i=[0:bit_count-1]) clip_block(i);
        translate([body_x-eps,strap_y,0]) cube([strap_length+eps,strap_w,strap_t]);
    }
}
module finished_cast(){
    difference(){
        union() {cast_blank();stud();}
        for(i=[0:bit_count-1]) clip_core(i,-eps,eps);
        for(i=[0:strap_holes-1]) strap_hole(i,-eps,strap_t+2*eps);
    }
}
module insert_block(){
    translate([stud_x-insert_x/2,stud_y-insert_y/2,-insert_z])
      cube([insert_x,insert_y,insert_z]);
}
module insert_half(side=0){
    intersection(){
      difference(){insert_block();stud();}
      translate([stud_x+(side==0?-insert_x/2:0),stud_y-insert_y/2,-insert_z])
        cube([insert_x/2,insert_y,insert_z]);
    }
}
module tray(){
    difference(){
      body_outline(-mold_floor,max_h+mold_floor,mold_wall);
      body_outline(0,max_h+eps);
      translate([stud_x-insert_x/2-insert_clearance/2,stud_y-insert_y/2-insert_clearance/2,-mold_floor-eps])
        cube([insert_x+insert_clearance,insert_y+insert_clearance,mold_floor+eps]);
    }
}
module lid_core(){
    difference(){
      union(){
        difference(){
          union(){
            translate([insert_clearance,insert_clearance,0])
              cube([body_x-2*insert_clearance,body_y-2*insert_clearance,max_h+rail_h]);
            translate([body_x-insert_clearance-2*eps,strap_y+insert_clearance,0])
              cube([strap_length+2*eps,strap_w-2*insert_clearance,max_h+rail_h]);
          }
          cast_blank();
        }
        for(i=[0:bit_count-1])
          clip_core(i,insert_clearance,max_h-clip_h(i)+rail_h);
        // Perimeter flange sits on tray rim, above cast.
        for(y=[-mold_wall,body_y-insert_clearance]) translate([-mold_wall,y,max_h])
            cube([body_x+2*mold_wall,mold_wall+insert_clearance+eps,rail_h]);
        translate([body_x-eps,strap_y-mold_wall,max_h])
           cube([strap_length+mold_wall+eps,mold_wall+insert_clearance+eps,rail_h]);
        translate([body_x-eps,strap_y+strap_w-insert_clearance,max_h])
           cube([strap_length+mold_wall+eps,mold_wall+insert_clearance+eps,rail_h]);
        for(i=[0:strap_holes-1]) strap_hole(i,0,strap_t+eps);
      }
      // Each raised lip has a vent at both ends. Central sheet and strap
      // also have witness vents. Remove thin cast flash/vent nubs.
      for(i=[0:bit_count-1],sy=[2,bits[i][2]-2],sx=[-1,1])
        translate([clip_x(i)+sx*(clip_w(i)+mouth(i))/4,clip_y(i)+sy,clip_h(i)-eps])
           cylinder(d=1.6,h=max_h+rail_h-clip_h(i)+2*eps,$fn=20);
      for(x=[15:25:body_x-8]) translate([x,body_y/2,web_t-eps])
           cylinder(d=1.6,h=max_h+rail_h-web_t+2*eps,$fn=20);
      translate([body_x+strap_length/2,strap_y+2.0,strap_t-eps])
           cylinder(d=1.6,h=max_h+rail_h-strap_t+2*eps,$fn=20);
    }
}
module bit(i){
    x=clip_x(i); y=i%2==0?0:body_y;
    color([0.62,0.67,0.72]) translate([x,y,center_z(i)]) rotate([i%2==0?-90:90,0,0]) {
        cylinder(d=corner_d(i),h=bits[i][1]-7,$fn=6);
        translate([0,0,bits[i][1]-7]) cylinder(d1=bits[i][0],d2=bits[i][0]*.4,h=7);
    }
}
// Neutral-line roll visualization: rigid sections on nominal circle, flexible
// web represented as an annulus; this is not a silicone mechanics simulation.
module roll_transform(x){
    r=roll_trial_radius; theta=x/r*180/PI;
    translate([r*sin(theta),0,r*(1-cos(theta))])
      rotate([0,-theta,0]) translate([-x,0,-web_t/2]) children();
}
module ring_sheet(a0,a1,r,t,y,w) {
    translate([0,y+w,roll_trial_radius]) rotate([0,90,0]) rotate([90,0,0])
      rotate([0,0,a0]) rotate_extrude(angle=a1-a0,$fn=160)
        translate([r-t/2,0]) square([t,w]);
}
module rolled_piece(i){
    roll_transform(clip_x(i)) {
      color([0.08,0.56,0.49]) difference(){clip_block(i);clip_core(i,-eps,eps);}
      bit(i);
    }
}
module strap_ramp_slice(theta,rs){
    r=roll_trial_radius;
    translate([rs*sin(theta),body_y/2,r-rs*cos(theta)])
      rotate([0,-theta,0]) cube([eps,strap_w,strap_t],center=true);
}
module rolled_strap(){
    r=roll_trial_radius; a=body_x/r*180/PI;
    rs=strap_radius;
    color([0.14,0.69,0.55]) difference(){
      union(){
        // Continuous transition joins the cast root across the narrow
        // seam, then joins the outer arc. No radial teleport at the root.
        for(i=[0:strap_ramp_steps-1]) hull(){
          strap_ramp_slice(a+i*strap_ramp_angle*180/PI/strap_ramp_steps,ramp_r(i));
          strap_ramp_slice(a+(i+1)*strap_ramp_angle*180/PI/strap_ramp_steps,ramp_r(i+1));
        }
        ring_sheet(360-eps,360+(strap_length*buckle_design_stretch-strap_ramp_len)/rs*180/PI,rs,strap_t,strap_y,strap_w);
      }
      for(i=[0:strap_holes-1]){
        t=360+((first_hole_center+i*strap_hole_pitch)*buckle_design_stretch-strap_ramp_len)/rs*180/PI;
        translate([rs*sin(t),body_y/2,r-rs*cos(t)]) rotate([0,-t,0])
          scale([buckle_design_stretch,1,1]) cylinder(d=strap_hole_d,h=strap_t+2,center=true);
      }
    }
}
module rolled_stud(){roll_transform(stud_x) stud();}
module rolled_layout(){
    r=roll_trial_radius; a=body_x/r*180/PI;
    color([0.08,0.56,0.49]) ring_sheet(0,a,r,web_t,0,body_y);
    for(i=[0:bit_count-1]) rolled_piece(i);
    color([0.08,0.56,0.49]) rolled_stud();
    rolled_strap();
}
module rolled_pair_collision() {
    union() for(i=[0:bit_count-2],j=[i+1:bit_count-1])
      intersection(){rolled_piece(i);rolled_piece(j);}
}
module layout(){
    color([0.08,0.56,0.49]) finished_cast();
    for(i=[0:bit_count-1]) if(i!=2) bit(i);
}
module assembly(){
    color([0.7,0.75,0.83]) tray();
    color("silver") insert_half(0);
    color("lightblue") insert_half(1);
    color([0.91,0.65,0.15]) translate([0,0,26]) lid_core();
    translate([0,body_y+15,-mold_floor]) layout();
}
if(target=="tray") translate([mold_wall,mold_wall,mold_floor]) tray();
else if(target=="lid") translate([mold_wall,body_y+mold_wall,max_h+rail_h]) rotate([180,0,0]) lid_core();
else if(target=="insert_left") translate([-stud_x+insert_x/2,-stud_y+insert_y/2,insert_z]) insert_half(0);
else if(target=="insert_right") translate([-stud_x,-stud_y+insert_y/2,insert_z]) insert_half(1);
else if(target=="cast") finished_cast();
else if(target=="layout") layout();
else if(target=="rolled") rolled_layout();
else if(target=="rolled_collision") rolled_pair_collision();
else if(target=="buckle_collision") intersection(){rolled_stud();rolled_strap();}
else if(target=="strap_shell_collision") intersection(){rolled_strap();ring_sheet(0,body_x/roll_trial_radius*180/PI-0.1,roll_trial_radius,web_t,0,body_y);}
else if(target=="strap_piece_collision") intersection(){rolled_strap();union() for(i=[0:bit_count-1]) rolled_piece(i);}
else if(target=="actual_cavity") difference(){ union(){body_outline(0,max_h);stud();} lid_core(); }
else if(target=="mold_collision") intersection(){tray();lid_core();}
else if(target=="insert_collision") intersection(){tray(); union(){insert_half(0); insert_half(1);}}
else assembly();
