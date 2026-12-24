include <parameters.scad>

// X along roll strip, Y along bit shanks, Z upward. Cast part datum Z=0.
target = "trial_assembly";
trial_w = len(trial_mouths)*pitch;
trial_y = grip_length;
module clip_outer(x, y=0) {
    translate([x-clip_w/2,y,web_t-eps]) cube([clip_w,grip_length,clip_h-web_t+eps]);
}
module c_core(x, y, mouth, h=grip_length, extend=0) {
    translate([x,y,center_z]) rotate([-90,0,0]) cylinder(d=bore_d,h=h);
    translate([x-mouth/2,y,center_z]) cube([mouth,h,clip_h-center_z+extend]);
}
module trial_blank() {
    union(){
        cube([trial_w,trial_y,web_t]);
        for(i=[0:len(trial_mouths)-1]) clip_outer((i+0.5)*pitch);
    }
}
module trial_cast() {
    difference() {
        trial_blank();
        for(i=[0:len(trial_mouths)-1])
            c_core((i+.5)*pitch,-eps,trial_mouths[i],trial_y+2*eps,eps);
    }
}
module mold_tray() {
    difference() {
        translate([-mold_wall,-mold_wall,-mold_floor])
            cube([trial_w+2*mold_wall,trial_y+2*mold_wall,clip_h+mold_floor]);
        translate([0,0,0]) cube([trial_w,trial_y,clip_h+eps]);
    }
}
module mold_comb() {
    union() {
        for(i=[0:len(trial_mouths)-1])
            c_core((i+.5)*pitch,insert_clearance,trial_mouths[i],trial_y-2*insert_clearance,core_rail_h);
        // Above the parting plane extend the stem to join both rails.
        for(i=[0:len(trial_mouths)-1])
            translate([(i+.5)*pitch-trial_mouths[i]/2,-eps,clip_h])
                cube([trial_mouths[i],trial_y+2*eps,core_rail_h]);
        // Filler bars leave a 2.4 mm flexible web between the raised clips.
        // Each removable bar is open above the tray and joins the two end rails.
        gx=(pitch-clip_w)/2;
        for(i=[0:len(trial_mouths)]) {
            x = i==0 ? 0 : i*pitch-gx;
            w = (i==0 || i==len(trial_mouths)) ? gx : 2*gx;
            cx=x+(i==0?insert_clearance:0);
            cw=w-((i==0 || i==len(trial_mouths))?insert_clearance:0);
            translate([cx,insert_clearance,web_t]) cube([cw,trial_y-2*insert_clearance,clip_h+core_rail_h-web_t]);
            translate([cx,-eps,clip_h]) cube([cw,trial_y+2*eps,core_rail_h]);
        }
        for(y=[-mold_wall,trial_y]) translate([-mold_wall,y,clip_h])
            cube([trial_w+2*mold_wall,mold_wall,core_rail_h]);
        // Locators outside wetted region: stepped lips with 0.3mm side play.
        for(side=[0,1]) for(y=[-mold_wall,trial_y]) {
           x=side==0 ? -mold_wall-locator_clearance-2 : trial_w+mold_wall+locator_clearance;
           translate([x,y,clip_h-3]) cube([2,mold_wall,core_rail_h+3]);
           translate([side==0 ? x : x-locator_clearance-eps,y,clip_h])
              cube([2+locator_clearance+eps,mold_wall,core_rail_h]);
        }
        for(side=[0,1]) {
           y=side==0 ? -mold_wall-locator_clearance-2 : trial_y+mold_wall+locator_clearance;
           translate([-mold_wall,y,clip_h-3]) cube([trial_w+2*mold_wall,2,core_rail_h+3]);
           translate([-mold_wall,side==0 ? y : y-locator_clearance-eps,clip_h])
              cube([trial_w+2*mold_wall,2+locator_clearance+eps,core_rail_h]);
        }
    }
}
module bit(x,y,flip=false){
    // Only representative shank, not a specific bit profile.
    color([0.56,0.61,0.66]) translate([x,y,center_z])
        rotate([flip?90:-90,0,0]) union(){
            cylinder(d=bit_af/cos(30),h=bit_length-7,$fn=6);
            translate([0,0,bit_length-7]) cylinder(d1=bit_af,d2=3,h=7);
        }
}
module trial_assembly() {
    color([0.78,0.83,0.9]) mold_tray();
    color([0.92,0.62,0.14]) translate([0,0,16]) mold_comb();
    color([0.09,0.55,0.47]) translate([trial_w+15,0,-mold_floor]) trial_cast();
    for(i=[0:len(trial_mouths)-2])
        translate([trial_w+15,0,-mold_floor]) bit((i+.5)*pitch,0);
}
module full_layout() {
    // Alternating axial polarity; both clip rows staggered in X.
    // For non-overlap and finger pinching, exposed ends lie on opposite sides.
    // Not yet released for casting. Count and width are example values.
    roll_y = 26;
    roll_x = pitch*roll_count;
    color([0.1,0.54,0.45]) difference(){
        union(){
            cube([roll_x,roll_y,web_t]);
            for(i=[0:roll_count-1])
                clip_outer((i+.5)*pitch,i%2==0?0:roll_y-grip_length);
            translate([roll_x-eps,(roll_y-strap_w)/2,0])
                cube([strap_length+eps,strap_w,strap_t]);
            translate([pitch/2,roll_y/2,eps]) rotate([180,0,0]) {
                cylinder(d=stud_neck_d,h=3);
                translate([0,0,3-eps]) cylinder(d1=stud_d,d2=stud_d-1,h=2);
            }
        }
        for(i=[0:roll_count-1])
            c_core((i+.5)*pitch,(i%2==0?0:roll_y-grip_length)-eps,trial_mouths[1],grip_length+2*eps,eps);
        for (i=[0:strap_hole_count-1]) translate([roll_x+strap_length-strap_hole_margin-i*strap_hole_pitch,roll_y/2,-eps])
            cylinder(d=strap_hole_d,h=strap_t+2*eps);
    }
    for(i=[0:roll_count-1])
        bit((i+.5)*pitch,i%2==0?grip_length:roll_y-grip_length,i%2==0);
}
if(target=="trial_tray") translate([mold_wall,mold_wall,mold_floor]) mold_tray();
else if(target=="trial_comb") translate([0,0,clip_h+core_rail_h]) rotate([180,0,0]) mold_comb();
else if(target=="trial_cast") trial_cast();
else if(target=="actual_cavity") difference(){ cube([trial_w,trial_y,clip_h]); mold_comb(); }
else if(target=="mold_collision") intersection(){mold_comb();mold_tray();}
else if(target=="full_layout") full_layout();
else trial_assembly();
