// Trial geometry only. The machine's own original feet remain attached.
// +Z points upward in service; mold is inverted relative to finished pad.
include <parameters.scad>
part = "mold";
pd = spreader_d+spreader_recess_clearance;
assert(pad_top_d > pd+4);
assert(spreader_d > foot_d+foot_pocket_clearance+5);
assert(pad_h > spreader_recess+6);
assert(spreader_plate > spreader_recess);
module pad_blank() {
    cylinder(h=pad_h,d1=pad_base_d,d2=pad_top_d);
}
module pad() {
    difference() {
        pad_blank();
        // Recess is wider at entry and free of undercuts.
        translate([0,0,pad_h-spreader_recess]) cylinder(h=spreader_recess+eps,d1=pd,d2=pd+1);
    }
}
module spreader(pocket_d=foot_d+foot_pocket_clearance) {
    assert(pocket_d>0 && spreader_d>pocket_d+5);
    difference(){
        cylinder(h=spreader_plate+seat_depth,d=spreader_d);
        translate([0,0,spreader_plate]) cylinder(h=seat_depth+eps,d1=pocket_d,d2=pocket_d+1);
    }
}
module mold(){
    // Fill to rim; cavity is upside down. Taper aids upward demolding.
    // No undercut: widest section at open lip.
    difference(){
        cylinder(h=mold_floor+pad_h+mold_freeboard,d=pad_base_d+2*mold_wall);
        translate([0,0,mold_floor+pad_h]) rotate([180,0,0]) pad();
        translate([0,0,mold_floor+pad_h-eps]) cylinder(h=mold_freeboard+2*eps,d=pad_base_d);
    }
}
module tpu(pocket_d=foot_d+foot_pocket_clearance) {
    difference(){
        pad_blank();
        translate([0,0,pad_h-seat_depth]) cylinder(h=seat_depth+eps,d1=pocket_d,d2=pocket_d+1);
    }
}
module assembly(){
    color([0.22,0.62,0.60]) pad();
    color([0.20,0.24,0.30]) translate([0,0,pad_h-spreader_recess]) spreader();
    // Visual only; estimated foot envelope, not supplied model.
    color([0.55,0.55,0.57]) translate([0,0,pad_h-spreader_recess+spreader_plate]) cylinder(h=foot_h,d=foot_d);
}
module diagram(){
    translate([-88,0,0]) color([0.72,0.75,0.79]) mold();
    color([0.22,0.62,0.60]) pad();
    translate([0,0,pad_h+7]) color([0.20,0.24,0.30]) spreader();
    translate([88,0,0]) assembly();
}
if(part=="mold") mold();
else if(part=="spreader") spreader();
else if(part=="spreader_small") spreader(pocket_variants[0]);
else if(part=="spreader_medium") spreader(pocket_variants[1]);
else if(part=="pad") pad();
else if(part=="tpu") tpu();
else if(part=="assembly") assembly();
else if(part=="diagram") diagram();
else assert(false,"unknown part");
