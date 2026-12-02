// PU AB胶用电钻搅拌棒
// Units: mm.  Print material: PA6-CF; drill chuck: solid 10 mm shank.
// The three blades share a 28 degree pitch and pump downward.

$fn = 96;

MIXER_CHUCK_D = 10;
MIXER_CHUCK_H = 40;
MIXER_SHAFT_D = 6.5;
MIXER_TRANSITION_H = 7;
MIXER_TOTAL_H = 124;
MIXER_HEAD_Z = 5;

module paddle_wing(angle=0) {
    // Radial blade span 7..18 mm, pitched downward for axial flow.
    rotate([0,0,angle])
        rotate([0,-28,0])
            translate([7,-3.5,MIXER_HEAD_Z])
                hull() {
                    cube([2,7,3.2]);
                    translate([11,0,0]) cube([2,7,3.2]);
                }
}

module pu_mixer() {
    union() {
        // Solid 10 mm drill chuck section.
        cylinder(d=MIXER_SHAFT_D,h=MIXER_TOTAL_H-MIXER_CHUCK_H-MIXER_TRANSITION_H);
        // 7 mm gradual transition, about 27 degrees, no support required.
        translate([0,0,MIXER_TOTAL_H-MIXER_CHUCK_H-MIXER_TRANSITION_H])
            cylinder(d1=MIXER_SHAFT_D,d2=MIXER_CHUCK_D,h=MIXER_TRANSITION_H);
        translate([0,0,MIXER_TOTAL_H-MIXER_CHUCK_H])
            cylinder(d=MIXER_CHUCK_D,h=MIXER_CHUCK_H);

        // Hub plus three pitched blades, near the cup bottom.
        translate([0,0,MIXER_HEAD_Z-2]) cylinder(d=12,h=7);
        paddle_wing(0);
        paddle_wing(120);
        paddle_wing(240);
        // Rounded nose keeps the blade plane about 1.5–2 mm above the bottom.
        sphere(d=8);
    }
}

pu_mixer();
