include <parameters.scad>
assert(len(bits)>=2 && len(bits)<=80,"invalid bit count");
assert(anchor_z>panel_t,"hinge anchor below panel");
module slot_transform(p,i){
  near=slot_near(p,i);
  translate([near?tail_inset:W-tail_inset,yy(p,i),0])rotate([0,0,near?-90:90])children();
}
module clip(p,i){
 b=row(p)[i];slot_transform(p,i)translate([-cw(b)/2,0,panel_t-e])cube([cw(b),b[2],ch(b)-panel_t+e]);
}
module core(p,i,ym=0,extend=0){
 b=row(p)[i];slot_transform(p,i){
 translate([0,ym,cz(b)])rotate([-90,0,0])cylinder(d=bd(b),h=b[2]-2*ym);
 translate([-mouth(b)/2,ym,cz(b)])cube([mouth(b),b[2]-2*ym,ch(b)-cz(b)+extend]);
 }
}
// Soft shell: continuous rounded-edge low rim, two broad outer latches.
// A has a flexible blind-pocket tab; B has shallow rounded catch ridges.
module xz_round(xc,y0,z0,w,depth,h,r){
 hull()for(dx=[-w/2+r,w/2-r],dz=[r,h-r])
 translate([xc+dx,y0+depth,z0+dz])rotate([90,0,0])cylinder(r=r,h=depth,$fn=28);
}
// Horizontal through hole in the flexible tab. The mold uses a separate
// removable pin comb rather than a rigid topological lock through the loop.
module snap_hole(xc,diam=snap_hole_d,y0=-latch_out-e,y1=-latch_y_gap+e){
 translate([xc,y0,snap_center_z])rotate([-90,0,0])cylinder(d=diam,h=y1-y0,$fn=64);
}
module latch_tab(xc){
 difference(){
   union(){
     // Radiused heel rooted into the lower panel and its smooth rim.
     xz_round(xc,-latch_out,panel_t-.1,latch_w,latch_out+.7,closed_t/2-panel_t-.28,.85);
     // Wide pull ear with curved corners, no square block at the contact.
     xz_round(xc,-latch_out,closed_t/2-1.1,latch_w,latch_t,snap_center_z+3.2-(closed_t/2-1.1),1.4);
     // Smooth broadened lower heel via hull into upper tongue.
     hull(){
      xz_round(xc,-latch_out,closed_t/2-1.8,latch_w,2.1,.9,.35);
      xz_round(xc,-latch_out,closed_t/2-.6,latch_w-.6,latch_t,.9,.35);
     }
   }
   // Use exactly the actual pin profile as the design negative.
   pin_core(xc);

 }
}
module catch_ridge(xc){
 // Rounded shallow mushroom facing outward on B. Root fillet blends
 // into the rim and the shallow dome/underhead guide elastic push-on.
 zc=closed_t-snap_center_z;
 translate([xc,.3,zc])rotate([90,0,0])rotate_extrude($fn=72)
   polygon(concat([[0,0],[snap_neck_d/2+snap_root_fillet,0]],
      [for(i=[0:12]) [snap_neck_d/2+snap_root_fillet*(1-sin(i*90/12)),
                        .3+snap_root_fillet*(1-cos(i*90/12))]],
      [[snap_neck_d/2,.3+snap_neck_h-.18]],
      [for(i=[0:12])[snap_neck_d/2+.18*(1-cos(i*90/12)),.3+snap_neck_h-.18+.18*sin(i*90/12)]],
      [[snap_head_d/2-.25,.3+snap_neck_h],
       [snap_head_d/2,.3+snap_neck_h+.25]],
      [for(i=[0:16])[(snap_head_d/2)*cos(i*90/16),.3+snap_neck_h+.25+(snap_head_h-.25)*sin(i*90/16)]],
      [[0,.3+snap_neck_h+snap_head_h]]));
}
module smooth_rim(){
  union(){
   // Three smooth uninterrupted walls meeting along a neat seam.
   translate([0,0,panel_t-e])cube([W,wall,rim_top-panel_t+e]);
   for(x0=[0,W-wall])translate([x0,wall,panel_t-e])cube([wall,D-wall,rim_top-panel_t+e]);
   // Full-width raised hinge spine, short leaf attached near the midplane.
   translate([0,D-wall,panel_t-e])cube([W,wall,anchor_z+hinge_t/2-panel_t+e]);
  }
}
module edge_rim(p){
 union(){smooth_rim();for(xc=[W/3,2*W/3])if(p==0)latch_tab(xc);else catch_ridge(xc);}
}
module blank(p){
 union(){cube([W,D,panel_t]);for(i=[0:len(row(p))-1])clip(p,i);edge_rim(p);}
}
module panel(p){
 difference(){blank(p);for(i=[0:len(row(p))-1])core(p,i,-e,e);}
}
module bit(p,i){
 b=row(p)[i];slot_transform(p,i)translate([0,0,cz(b)])rotate([-90,0,0]){
 cylinder(d=cd(b),h=b[1]-7,$fn=6);
 translate([0,0,b[1]-7])cylinder(d1=b[0],d2=b[0]*.4,h=7);
 }
}
module panel_view(p,omit=false){
 color([.08,.55,.46])panel(p);for(i=[0:len(row(p))-1]) if(!omit||i!=2)color(escape(row(p)[i][3])?[.7,.48,.17]:[.65,.68,.72])bit(p,i);
}
module panel_rigid(p){union(){panel(p);for(i=[0:len(row(p))-1])bit(p,i);}}
module inner_rigid(p){union(){difference(){union(){cube([W,D,panel_t]);for(i=[0:len(row(p))-1])clip(p,i);}for(i=[0:len(row(p))-1])core(p,i,-e,e);}for(i=[0:len(row(p))-1])bit(p,i);}}
module fold_B(angle){
    rr=angle>0?L/(angle*PI/180):0;
    ey=angle>0?D+rr*sin(angle):D+L;
    ez=angle>0?anchor_z+rr*(1-cos(angle)):anchor_z;
    translate([0,ey,ez])rotate([angle,0,0])mirror([0,1,0])translate([0,-D,-anchor_z])children();
}

// Elliptical root blend: derivative is vertical at the spine and
// horizontal at the thin bridge. The same profile drives the folded root.
function root_extra_at(s)=s>=hinge_root_run?0:hinge_root_extra*(1-sqrt(max(0,1-pow(1-s/hinge_root_run,2))));
module flat_hinge(){
 translate([hinge_side_inset,D,anchor_z])rotate([90,0,90])linear_extrude(height=W-2*hinge_side_inset)
 polygon(concat([[-e,hinge_t/2],[L+e,hinge_t/2],[L+e,-hinge_t/2-hinge_root_extra]],
   [for(i=[0:32]) [L-(i==0?-e/2:hinge_root_run*i/32),-hinge_t/2-root_extra_at(hinge_root_run*i/32)]],
   [for(i=[32:-1:0]) [i==0?-e/2:hinge_root_run*i/32,-hinge_t/2-root_extra_at(hinge_root_run*i/32)]],
   [[-e,-hinge_t/2-hinge_root_extra]]));
}
module hinge_slice(angle,rr,extra){
 translate([hinge_side_inset,D+rr*sin(angle),anchor_z+rr*(1-cos(angle))])
 rotate([angle,0,0])translate([0,-e/2,-hinge_t/2-extra])
 cube([W-2*hinge_side_inset,e,hinge_t+extra]);
}
module flex_hinge(angle){
 if(angle==0)flat_hinge();
 else{
  rr=L/(angle*PI/180);
  union(){
   translate([hinge_side_inset,D,anchor_z+rr])rotate([0,90,0])
     rotate_extrude(angle=angle,$fn=128)translate([rr-hinge_t/2,0])square([hinge_t,W-2*hinge_side_inset]);
   for(side=[0,1],i=[0:31]) hull(){
    u=hinge_root_run*i/32;v=hinge_root_run*(i+1)/32;
    hinge_slice(side==0?u/L*angle:angle-u/L*angle,rr,root_extra_at(u));
    hinge_slice(side==0?v/L*angle:angle-v/L*angle,rr,root_extra_at(v));
   }
  }
 }
}
module closed_hinge(){color([.16,.7,.57])flex_hinge(180);}
module clip_bit_only(p){
 union(){for(i=[0:len(row(p))-1]){
  difference(){clip(p,i);core(p,i,-e,e);}bit(p,i);
 }}
}
module layout(){panel_view(0,true);translate([0,2*D+L,0])mirror([0,1,0])panel_view(1);color([.16,.7,.57])flat_hinge();}
module closed(){panel_view(0);translate([0,0,closed_t])mirror([0,0,1])panel_view(1);closed_hinge();}

// Shared mold casts one continuous sheet, two rows and all perimeter fingers.
// The 0.3-mm raised hinge floor sets the 1.2-mm hinge thickness.
module flat_blank(){
 union(){
  blank(0);
  translate([0,Y,0])mirror([0,1,0])blank(1);
  flat_hinge();
 }
}
module flat_cast(){
 union(){
  panel(0);
  translate([0,Y,0])mirror([0,1,0])panel(1);
  flat_hinge();
 }
}
module hinge_floor(){
    difference(){
      translate([0,D,-e])cube([W,L,anchor_z-hinge_t/2+e]);
      flat_hinge();
    }
}
module pin_channel(xc){
 translate([xc,-latch_margin-mold_wall-e,snap_center_z])rotate([-90,0,0])
   cylinder(d=pin_channel_d,h=latch_margin+mold_wall+.55,$fn=64);
}
module pin_channels(){for(xc=[W/3,2*W/3])pin_channel(xc);}
module pin_core(xc){
 union(){
  // Guide shaft, outer lead-in, hole shaft, inner lead-in, guide tip.
  translate([xc,pin_bar_y0+pin_bar_depth-.3,snap_center_z])rotate([-90,0,0])
    cylinder(d=snap_hole_d+snap_leadin,h=-latch_out-(pin_bar_y0+pin_bar_depth-.3)+e,$fn=64);
  translate([xc,-latch_out,snap_center_z])rotate([-90,0,0])
    cylinder(d1=snap_hole_d+snap_leadin,d2=snap_hole_d,h=.28+e,$fn=64);
  translate([xc,-latch_out+.28-e,snap_center_z])rotate([-90,0,0])
    cylinder(d=snap_hole_d,h=latch_out-latch_y_gap-.56+2*e,$fn=64);
  translate([xc,-latch_y_gap-.28,snap_center_z])rotate([-90,0,0])
    cylinder(d1=snap_hole_d,d2=snap_hole_d+snap_leadin,h=.28+e,$fn=64);
  translate([xc,-latch_y_gap,snap_center_z])rotate([-90,0,0])
    cylinder(d=snap_hole_d+snap_leadin,h=latch_y_gap+.35,$fn=64);
 }
}
module pin_comb(){
 union(){
  translate([W/3-4,pin_bar_y0,snap_center_z-3.5])cube([W/3+8,pin_bar_depth,7]);
  for(xc=[W/3,2*W/3])pin_core(xc);
 }
}
module mold_tray(){
 difference(){
  union(){
   difference(){
    translate([-mold_wall,-latch_margin-mold_wall,-mold_floor])
       cube([W+2*mold_wall,Y+2*latch_margin+2*mold_wall,max_h+mold_floor]);
    translate([0,-latch_margin,0])cube([W,Y+2*latch_margin,max_h+e]);
   }
   hinge_floor();
  }
  pin_channels();
 }
}
module vent(x0,y0,z0){
 translate([x0,y0,z0-e])cylinder(d=1.2,h=max_h+rail_h-z0+2*e,$fn=16);
}
module row_vents(p){
 for(i=[0:len(row(p))-1], yy=[2,row(p)[i][2]-2],sign=[-1,1])
    slot_transform(p,i)vent(sign*(cw(row(p)[i])+mouth(row(p)[i]))/4,yy,ch(row(p)[i]));
 // Continuous rim vent row and two broad latch cavities.
 for(xx=[6:12:W-6]){
   vent(xx,wall/2,rim_top);
   vent(xx,D-wall/2,anchor_z+hinge_t/2);
 }
 for(yy=[6:12:D-6]){
   vent(wall/2,yy,rim_top);
   vent(W-wall/2,yy,rim_top);
 }
 for(xc=[W/3,2*W/3]){
   if(p==0)vent(xc,-latch_out/2,snap_center_z+3.2);
   else vent(xc,-snap_neck_h-.3,closed_t-snap_center_z+snap_head_d/2-.1);
 }
}
module mold_lid(){
 difference(){
  union(){
   difference(){
    translate([insert_clearance,-latch_margin+insert_clearance,0])
       cube([W-2*insert_clearance,Y+2*latch_margin-2*insert_clearance,max_h+rail_h]);
    flat_blank();
    translate([-e,D-e,-2*e])cube([W+2*e,L+2*e,anchor_z-hinge_t/2+4*e]);
   }
   for(i=[0:len(A)-1])core(0,i,insert_clearance,max_h-ch(A[i])+rail_h);
   translate([0,Y,0])mirror([0,1,0])for(i=[0:len(B)-1])core(1,i,insert_clearance,max_h-ch(B[i])+rail_h);
   // Rectangular stop lip sits on the tray rim.
   difference(){
      translate([-mold_wall,-latch_margin-mold_wall,max_h])cube([W+2*mold_wall,Y+2*latch_margin+2*mold_wall,rail_h]);
      translate([insert_clearance+e,-latch_margin+insert_clearance+e,max_h-e])cube([W-2*insert_clearance-2*e,Y+2*latch_margin-2*insert_clearance-2*e,rail_h+2*e]);
   }
  }
  pin_channels();
  row_vents(0);
  translate([0,Y,0])mirror([0,1,0])row_vents(1);
  for(x0=[10:15:W-5])vent(x0,D+L/2,anchor_z+hinge_t/2);
  // Broad base sheet: extra vent row along each exposed tip region.
  for(x0=[10:15:W-5]){
      vent(x0,D-4,panel_t);
      vent(x0,Y-D+4,panel_t);
  }
 }
}
module assembly(){
 color([.72,.79,.88])mold_tray();
 color([.92,.63,.19])translate([0,0,28])mold_lid();
 color([.46,.51,.62])translate([0,-12,0])pin_comb();
 translate([W+15,0,-mold_floor])layout();
}
if(target=="manifest") echo(["BIT_FOLD_MANIFEST",
 ["panel_width_mm",W],["panel_depth_mm",D],["hinge_length_mm",L],["hinge_radius_mm",R],
 ["hinge_t_mm",hinge_t],["hinge_root_t_mm",hinge_t+hinge_root_extra],
 ["hinge_root_blend_length_mm",hinge_root_run],["hinge_anchor_z_mm",anchor_z],
 ["hinge_nominal_surface_strain_pct",100*hinge_t/(2*R)],
 ["hinge_root_constant_curvature_upper_geom_pct",100*(hinge_t+hinge_root_extra)/(2*R)],
 ["hinge_outward_bulge_mm",R+hinge_t/2],["hinge_mode",hinge_mode],
 ["previous_hinge_length_mm",PI*(closed_t-panel_t)/2],["previous_hinge_outward_bulge_mm",(closed_t-panel_t)/2+.6],
 ["closed_thickness_mm",closed_t],["closed_width_mm",W],["closed_depth_mm",D+R+hinge_t/2+snap_neck_h+snap_head_h],
 ["outer_x_mm",W+2*mold_wall],["outer_y_mm",Y+2*latch_margin+2*mold_wall],["flat_length_mm",Y],
 ["oversize_back_clearance_mm",large_top>0?closed_t-panel_t-large_top:-1],
 ["tail_inset_mm",tail_inset],["panel_t_mm",panel_t],
 ["slots",[[for(i=[0:len(A)-1])slot_record(0,i)],[for(i=[0:len(B)-1])slot_record(1,i)]]],
 ["snap_fit", [["hole_d_mm",snap_hole_d],["neck_d_mm",snap_neck_d],["head_d_mm",snap_head_d],
 ["hole_leadin_max_d_mm",snap_hole_d+snap_leadin],["neck_shoulder_axial_clearance_mm",snap_neck_h-latch_out],
 ["head_hole_nominal_diameter_extension_pct",100*(snap_head_d/snap_hole_d-1)],
 ["hole_neck_axis_alignment_mm",0],["pin_channel_d_mm",pin_channel_d]]]]);
else if(target=="tray")translate([mold_wall,latch_margin+mold_wall,mold_floor])mold_tray();
else if(target=="pin_comb")translate([0,snap_center_z+4,-pin_bar_y0])rotate([90,0,0])pin_comb();
else if(target=="lid")translate([mold_wall,Y+latch_margin+mold_wall,max_h+rail_h])rotate([180,0,0])mold_lid();
else if(target=="cast")flat_cast();
else if(target=="layout")layout();
else if(target=="closed")closed();
else if(target=="snap_section"){
  color([.12,.6,.48])render()intersection(){panel(0);translate([W/3-.25,-5,0])cube([.5,9,closed_t+1]);}
  color([.85,.53,.17])render()intersection(){translate([0,0,closed_t])mirror([0,0,1])panel(1);translate([W/3-.25,-5,0])cube([.5,9,closed_t+1]);}
}
else if(target=="hinge_section"){
  color([.12,.6,.48])intersection(){flat_cast();translate([W/2-.25,D-4,0])cube([.5,L+8,anchor_z+2]);}
}
else if(target=="hinge_closed_section"){
  color([.12,.6,.48])intersection(){panel(0);translate([W/2-.25,D-4,0])cube([.5,8,closed_t+1]);}
  color([.85,.53,.17])intersection(){translate([0,0,closed_t])mirror([0,0,1])panel(1);translate([W/2-.25,D-4,0])cube([.5,8,closed_t+1]);}
  color([.16,.7,.57])intersection(){flex_hinge(180);translate([W/2-.25,D-4,0])cube([.5,8,closed_t+1]);}
}
else if(target=="closed_inspection"){
 color([.08,.55,.46,.50])panel(0);
 for(i=[0:len(A)-1])color(escape(A[i][3])?[.9,.55,.1]:[.62,.65,.7])bit(0,i);
 translate([0,0,closed_t])mirror([0,0,1]){
  color([.08,.55,.46,.16])panel(1);
  for(i=[0:len(B)-1])color(escape(B[i][3])?[.9,.55,.1]:[.25,.48,.75,.9])bit(1,i);
 }
 closed_hinge();
}
else if(target=="assembly")assembly();
else if(target=="escape_projection_collision") linear_extrude(height=1) union(){
 intersection(){
  projection(cut=false)union()for(i=[0:len(A)-1])if(escape(A[i][3])){clip(0,i);bit(0,i);}
  projection(cut=false)union()for(i=[0:len(B)-1]){clip(1,i);bit(1,i);}
 }
 intersection(){
  projection(cut=false)union()for(i=[0:len(B)-1])if(escape(B[i][3])){clip(1,i);bit(1,i);}
  projection(cut=false)union()for(i=[0:len(A)-1]){clip(0,i);bit(0,i);}
 }
}
else if(target=="pin_cast_collision")intersection(){pin_comb();flat_cast();}
else if(target=="pin_mold_collision")intersection(){translate([0,-pin_pull,0])pin_comb();union(){mold_tray();mold_lid();}}
else if(target=="mold_collision")intersection(){mold_tray();mold_lid();}
else if(target=="motion_inner")intersection(){inner_rigid(0);fold_B(fold_angle)inner_rigid(1);}
else if(target=="motion_rim_only")intersection(){smooth_rim();fold_B(fold_angle)smooth_rim();}
else if(target=="hinge_clearance")intersection(){flex_hinge(fold_angle);union(){clip_bit_only(0);fold_B(fold_angle)clip_bit_only(1);}}
else if(target=="motion_all")intersection(){panel_rigid(0);fold_B(fold_angle)panel_rigid(1);}
else if(target=="collision")intersection(){panel_rigid(0);translate([0,0,closed_t])mirror([0,0,1])panel_rigid(1);}
else layout();
