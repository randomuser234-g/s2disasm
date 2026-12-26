; ===========================================================================
; ----------------------------------------------------------------------------
; Object BB - sonic clone meant to follow him with seconds of delay
; ----------------------------------------------------------------------------
; Sprite_3BB7C:
ObjBB:
	tst.w	(Debug_placement_mode).w	;stop from use during debug otherwise buggy mappings
	beq.w	.continue
	rts
.continue:
	moveq	#0,d0
	move.b	routine(a0),d0
	move.w	ObjBB_Index(pc,d0.w),d1
	jmp	ObjBB_Index(pc,d1.w)
; ===========================================================================
; off_3BB8A:
ObjBB_Index:	offsetTable
		offsetTableEntry.w ObjBB_Init	; 0
		offsetTableEntry.w ObjBB_StartMove	; 2
		offsetTableEntry.w ObjBB_Main	; 4
; ===========================================================================
; BranchTo8_LoadSubObject
ObjBB_Init:
	addq.b	#2,routine(a0)	; => Obj01_Control
	move.w	#make_art_tile(ArtTile_ArtNem_Shield,1,0),art_tile(a0)
	jsr	Adjust2PArtPointer
AfterTiles:
	move.l	(MainCharacter+mappings),mappings(a0)	; load player mappings
	move.w	#$100,priority(a0)
	move.b	#$9,x_radius(a0)	;same height as tails
	move.b	#$F,y_radius(a0)
	move.b	#4,render_flags(a0)
	rts
; ===========================================================================
; BranchTo15_JmpTo39_MarkObjGone
ObjBB_StartMove:
	move.w	#5*60,invincibility_time(a0) ; 5 seconds until you die from standstill
	addq.b	#2,routine(a0)	; => Obj01_Control
	rts
ObjBB_Main:
	cmpi.b	#6,(MainCharacter+routine).w	; is Sonic already dead?
	blo.w	.notdead		; if yes, branch 
.dead:
	move.b	(MainCharacter+mapping_frame).w,mapping_frame(a0)
	move.b	(MainCharacter+render_flags).w,render_flags(a0)
	bra.s	.displayclone
.notdead
	move.w	#$F0,d1				; giving the object an even older entry
	move.w	(Sonic_Pos_Record_Index).w,d0
	lea	(Sonic_Pos_Record_Buf).w,a1
	cmpi.b	#ObjID_Tails,(MainCharacter+id).w	; is this Tails?
	bne.w	.issonic		; if not, branch
	move.w	(Tails_Pos_Record_Index).w,d0		;load tails data
	lea	(Tails_Pos_Record_Buf).w,a1
.issonic:
	sub.b	d1,d0
	lea	(a1,d0.w),a1
	move.w	(a1)+,x_pos(a0)			; Use previous player x_pos
	move.w	(a1)+,y_pos(a0)			; Use previous player y_pos
.recordmaps:
	lea	(Sonic_Maps_Record_Buf).w,a1
	lea	(a1,d0.w),a1
	move.b	(a1)+,mapping_frame(a0)			; Use previous player x_pos
	move.b	(a1)+,render_flags(a0)			; Use previous player y_pos


.skipupdatexypos:
	bsr.s	LowerCloneSafeTimer
	bsr.s	CheckIfDies
.displayclone:
	btst	#0,invincibility_time+1(a0)		;does the clone have invunerable time? (disable damage)
	bne.s	PlayerDontKill				; If there was any time left, don't display to indicate unhurtable.
	bsr.w	LoadCloneSonicDynPLC
	jmp	DisplaySprite
CheckIfDies:
	tst.b	(Update_HUD_timer).w	; has Sonic reached the end of the act?
	beq.s	CloneSafeInteractObj		; if yes, branch
	btst	#status_secondary.invincible,(MainCharacter+status_secondary).w	; is Sonic invincible?
	bne.s	CloneSafeInteractObj			; if yes, branch
	cmpi.b	#AniIDSonAni_InstaShield,(MainCharacter+anim).w	;is Sonic instashield
	beq.w	PlayerDontKill	;if yes, don't
	btst	#0,(MainCharacter+obj_control).w	; is Sonic interacting with another object that holds him in place or controls his movement somehow?
	bne.s	CloneSafeInteractObj			; if yes, branch to give clone timer to not hurt sonic
	tst.w	invincibility_time(a0)		;does the clone have invunerable time? (disable damage)
	bhi.s	PlayerDontKill	; If there was any time left, don't continue.

	move.w	(MainCharacter+x_pos).w,d0
	sub.w	x_pos(a0),d0
	add.w	#$E,d0	
	cmpi.w	#$1C,d0		;is the main character within this range?
	bhs.s	PlayerDontKill	;if not, don't die
CheckCloneY:
	move.w	(MainCharacter+y_pos).w,d0
	sub.w	y_pos(a0),d0
	add.w	#$E,d0
	cmpi.w	#$1C,d0		;is the main character within this range?
	bhs.s	PlayerDontKill	;if not, don't die
	
PlayerCollided:
	cmpi.b	#6,(MainCharacter+routine).w	; is Sonic already dead?
	bhs.w	PlayerDontKill		; if yes, branch 
	lea	(MainCharacter).w,a0
	jmp	KillCharacter
PlayerDontKill:
	rts
LowerCloneSafeTimer:
	tst.w	invincibility_time(a0)	;check the clone's safe timer
	beq.s	PlayerDontKill	; If there wasn't any time left, don't continue.
	subq.w	#1,invincibility_time(a0)
	rts
CloneSafeInteractObj:
	move.w	#1*60,invincibility_time(a0) ; 1 second of safety for sonic to leave the object
	btst	#0,(Level_frame_counter+1).w	;even frame
	bne.s	.noteven			;if not, branch
	subq.w	#1,invincibility_time(a0)	;flicker
.noteven:
	rts

; ---------------------------------------------------------------------------
; Clone Sonic pattern loading subroutine
; ---------------------------------------------------------------------------

LoadCloneSonicDynPLC:
	move.b	mapping_frame(a0),d0		; get the player's current frame
; loc_1B84E:
LoadCloneSonicDynPLC_Part2:
	cmp.b	(CloneSonic_LastLoadedDPLC).w,d0	; has the frame changed?
	beq.	.end			; if not, nothing to do
	move.b	d0,(CloneSonic_LastLoadedDPLC).w	; update cached frame number
	cmpi.b	#ObjID_Sonic,(MainCharacter+id).w	;is the character Sonic?
	beq.s	.sonic				;if yes, load his graphics
	cmpi.b	#ObjID_Tails,(MainCharacter+id).w	;is the character Tails?
	beq.s	.tails				;if yes, load his graphics
	cmpi.b	#ObjID_Knuckles,(MainCharacter+id).w	;is the character Knuckles?
	beq.s	.knuckles				;if yes, load his graphics
.sonic
	lea	(MapRUnc_Sonic).l,a2		; load Sonic DPLC table
	move.l	#ArtUnc_Sonic,d6		; base Sonic art pointer
	bra.s	.loadp1art
.tails
	lea	(MapRUnc_Tails).l,a2		; load Tails DPLC table
	move.l	#ArtUnc_Tails,d6		; base Tails art pointer
	bra.s	.loadp1art
.knuckles
	lea	(MapRUnc_Knuckles).l,a2		; load Knuckles DPLC table
	move.l	#ArtUnc_Knuckles,d6		; base Knuckles art pointer
.loadp1art:
	move.w	#tiles_to_bytes(ArtTile_ArtNem_Shield),d4	; starting VRAM tile
	jmp	(LoadDynPLC).l			; load DPLC
.end:
	rts					; return


; ===========================================================================
;Subroutine to let Tails fly ala Sonic 3 (prototype)
; ===========================================================================
Tails_Flight:
	tst.w	(Demo_mode_flag).w	; is demo mode on?
	bne.w	rts_TailsFlight		; if yes, no move
	;unused timer check, was used at one point	
	;tst.w	(Two_player_mode).w
	;bne.s	.skiptimercheck
	;tst.b	(Update_HUD_timer).w	; has Tails reached the end of the act?
	;beq.s	rts_TailsFlight		; if yes, don't fly
.skiptimercheck:
		btst	#2,status(a0)		; tails is rolling?
		beq.w	rts_TailsFlight		;if not, don't fly
		move.b	(Ctrl_2_Press_Logical).w,d0
		andi.b	#button_B_mask|button_C_mask|button_A_mask,d0 ; is A, B or C pressed?
		beq.s	rts_TailsFlight		;if not, don't fly
		btst	#button_up,(Ctrl_1_Held_Logical).w	; is up being pressed?
		bne.s	.skipcpucheck			; if yes, branch
		tst.w	(Tails_control_counter).w	; if CPU has control
		beq.s	rts_TailsFlight		;if yes, don't fly
.skipcpucheck:
		; we already checked this earlier...
		btst	#2,status(a0)
		beq.s	Offset_0x00E382
		bclr	#2,status(a0)
		;move.b	Obj_Height_2(a0),d1			
		;move.b	Obj_Height_3(a0),Obj_Height_2(a0)
		;move.b	Obj_Width_3(a0),Obj_Width_2(a0)
		;sub.b	Obj_Height_3(a0),d1
		;ext.w	d1
		;add.w	d1,obY(a0)
		;move.b	#id_Walk,anim(a0)

Offset_0x00E382:
		move.b	#1,double_jump_flag(a0)
		andi.b	#button_B_mask|button_C_mask,d0
		beq.s	.20anim
		move.b	#2,double_jump_flag(a0)

;Offset_0x00E394:
.20anim:
		move.b	#$F0,(Tails_flight_timer)	;would be 4 seconds, only run decrement every 2nd frame to get 8
		bsr.w	Tails_SetFlyingAnimation

;Offset_0x00E39A:
rts_TailsFlight:
		rts
; End of function Tails_Flight
;---------------------------------------------------------------------------------------------------------
Tails_StartFlying:
	;note this was used as reference to make animations work and WFZ fix and etc
	;Add Tails' flying and swimming to Sonic 2
	;(Original guide by Painto)
	;https://info.sonicretro.org/SCHG_How-to:Add_Tails%27_flying_and_swimming_to_Sonic_2

	;unused timer check, was used at one point for WFZ fix	
	;tst.w	(Two_player_mode).w	;2 player mode?
	;bne.s	.skiptimercheck		;if yes, don't use the timer to stop use of ability
	;tst.b	(Update_HUD_timer).w	; has Tails reached the end of the act?
	;beq.s	.noflying		; if yes, don't fly
.skiptimercheck:
		cmpi.b	#AniIDTailsAni_Fly,anim(a0)	;is tails in flying animation?
		beq.s	.flying		;if yes, fly		;otherwise don't fly
		cmpi.b	#AniIDTailsAni_Carry,anim(a0)	;is tails in flying animation?
		beq.s	.flying		;if yes, fly		;otherwise don't fly
		cmpi.b	#AniIDTailsAni_CarryUp,anim(a0)	;is tails in flying animation?
		beq.s	.flying		;if yes, fly		;otherwise don't fly
		cmpi.b	#AniIDTailsAni_Tired,anim(a0)	;is tails in flying animation?
		beq.s	.flying		;if yes, fly		;otherwise don't fly
		cmpi.b	#AniIDTailsAni_CarryTired,anim(a0)	;is tails in flying animation?
		beq.s	.flying		;if yes, fly		;otherwise don't fly
		cmpi.b	#AniIDTailsAni_Swim,anim(a0)	;is tails in flying animation?
		beq.s	.flying		;if yes, fly		;otherwise don't fly
		cmpi.b	#AniIDTailsAni_SwimUp,anim(a0)	;is tails in flying animation?
		beq.s	.flying		;if yes, fly		;otherwise don't fly
		cmpi.b	#AniIDTailsAni_SwimCarry,anim(a0)	;is tails in flying animation?
		beq.s	.flying		;if yes, fly		;otherwise don't fly
		cmpi.b	#AniIDTailsAni_SwimTired,anim(a0)	;is tails in flying animation?
		beq.s	.flying		;if yes, fly		;otherwise don't fly
	.noflying:
		move.b	#0,double_jump_flag(a0)
		move.b	#0,(Tails_carrying_Sonic).w
		rts
	.flying:
		bsr.w	Tails_SetFlyingAnimation
		cmpi.b	#1,double_jump_flag(a0)
		bne.s	FlyP1
		cmpi.b	#0,(Tails_flight_timer).w		;out of time?
		beq.s	Tails_Speed2			;if yes, no flying
		cmpi.b	#AniIDTailsAni_SwimCarry,anim(a0)	;is tails in swim carry animation?
		beq.s	Tails_Speed2	;if yes, fly		;if yes, don't fly
		move.b	(Ctrl_2_Press_Logical).w,d0
		andi.b	#button_B_mask|button_C_mask,d0		;$30?
		beq.s	Tails_Speed1
		subi.w	#$40,y_vel(a0)
		bra.s	Tails_Speed2

;Offset_0x00DC18:
Tails_Speed1:
		move.b	(Ctrl_2_Held_Logical).w,d0
		andi.b	#button_A_mask,d0		;2 flying styles, if A is held, smooth acceleration flight
		beq.s	Tails_Speed2		;if A isn't held, C must be pressed and will "bob" tails up in the air in multiple spirts, similar to jump
		subi.w	#$10,y_vel(a0)

;Offset_0x00DC28:
Tails_Speed2:
		addi.w	#8,y_vel(a0)
		cmpi.w	#-$100,y_vel(a0)
		bge.s	Fly_DoNothing
		move.w	#-$100,y_vel(a0)

;Offset_0x00DC3C:
Fly_DoNothing:
                rts
; ---------------------------------------------------------------------------

;Offset_0x00DC3E:
FlyP1:
		cmpi.b	#0,(Tails_flight_timer).w		;out of time?
		beq.s	FlyP3			;if yes, no flying
		cmpi.b	#AniIDTailsAni_SwimCarry,anim(a0)	;is tails in swim carry animation?
		beq.s	FlyP3	;if yes, fly		;if yes, don't fly
		move.b	(Ctrl_2_Press_Logical).w,d0
		andi.b	#button_B_mask|button_C_mask,d0
		beq.s	FlyP2
		tst.w	y_vel(a0)
		bmi.s	FlyP3
		subi.w	#$300,y_vel(a0)
		bra.s	FlyP3

;Offset_0x00DC56:
FlyP2:
		move.b	(Ctrl_2_Held_Logical).w,d0
		andi.b	#button_A_mask,d0
		beq.s	FlyP3
		tst.w	y_vel(a0)
		bmi.s	FlyP3
		subi.w	#$200,y_vel(a0)

;Offset_0x00DC6C:
FlyP3:
		addi.w	#8,y_vel(a0)
		rts
; End of function Tails_StartFlying
Tails_SonicControl:
		move.b	(Ctrl_1_Logical).w,d0
		andi.b	#button_left_mask|button_right_mask,d0
		beq.s	.ABC
		or.b	(Ctrl_2_Logical).w,d0
		move.b	d0,(Ctrl_2_Logical).w
.ABC:
		move.b	(Ctrl_1_Logical).w,d0
		andi.b	#button_A_mask,d0	;little issue, only A responds to flying
		beq.s	.BC
		or.b	(Ctrl_2_Logical).w,d0
		move.b	d0,(Ctrl_2_Logical).w
.BC:
		move.b	(Ctrl_1_Press_Logical).w,d0
		andi.b	#button_B_mask|button_C_mask,d0	;little issue, only A responds to flying
		beq.s	.donothing
		or.b	(Ctrl_2_Press_Logical).w,d0
		move.b	d0,(Ctrl_2_Press_Logical).w

.donothing:
		rts

Tails_SetFlyingAnimation:
		cmpi.b	#0,(Tails_flight_timer).w
		beq.s	Tails_FlyAnimNoTimer
		btst	#0,(Level_frame_counter+1).w	;every 2nd frame?
		beq.s	Tails_FlyAnimNoTimer				;if yes, then decrement the timer
		subq.b	#1,(Tails_flight_timer).w
Tails_FlyAnimNoTimer:
		clr.b	(Tails_CPU_jumping).w		;clear cpu thing, prevent spam of jump
		btst	#status.player.underwater,status(a0)			;underwater?	
		bne.w	.underwater			;if yes, play underwater animations
		cmpi.w	#4,(Tails_CPU_routine).w	; is tails flying in?
		beq.s	.nottired			;if yes, ignore other animations
		cmpi.b	#1,(Tails_carrying_Sonic).w		;carrying sonic?
		beq.s	.carry				;if yes, carrying animation
		cmpi.b	#0,(Tails_flight_timer).w		;out of time?
		beq.s	.flytired			;if yes, tired animation
.nottired:
		move.b	#AniIDTailsAni_Fly,anim(a0)
.sound:
		;sound effect
		move.b	(Level_frame_counter+1).w,d0
		addq.b	#8,d0
		andi.b	#$F,d0
		bne.s	.skipsound
		cmpi.w	#4,(Tails_CPU_routine).w	; is tails flying in?
		beq.s	.normalsound			;if yes, ignore other animations
		cmpi.b	#0,(Tails_flight_timer).w		;out of time?
		beq.s	.tiredsound			;if yes, tired animation
.normalsound
		move.w	#SndID_Flying,d0
		jsr	(PlaySound).l
		rts

.tiredsound:
		;sound effect
		move.w	#SndID_FlyingTired,d0
		jsr	(PlaySound).l
		rts
.carry:
		cmpi.b	#0,(Tails_flight_timer).w		;out of time?
		beq.s	.carrytired			;if yes, tired animation
		move.b	#AniIDTailsAni_Carry,anim(a0)
		tst.w	y_vel(a0)			;flying higher?
		bpl.s	.sound				;if not, don't do anim
		move.b	#AniIDTailsAni_CarryUp,anim(a0)		;otherwise, carry up animation
		bra.s	.sound
.carrytired:
		move.b	#AniIDTailsAni_CarryTired,anim(a0)
		bra.s	.sound
		
.flytired:	
		move.b	#AniIDTailsAni_Tired,anim(a0)
		bra.s	.sound
.skipsound:

		rts
.underwater:
		cmpi.w	#4,(Tails_CPU_routine).w	; is tails flying in?
		beq.s	.nottired2			;if yes, ignore other animations
		cmpi.b	#1,(Tails_carrying_Sonic).w		;carrying sonic?
		beq.s	.swimcarry				;if yes, carrying animation
		cmpi.b	#0,(Tails_flight_timer).w		;out of time
		beq.s	.swimtired			;if yes, tired animation
.nottired2:
		move.b	#AniIDTailsAni_Swim,anim(a0)
		cmpi.w	#4,(Tails_CPU_routine).w	; is tails flying in?
		beq.s	.skipsound			;if yes, ignore other animations
		tst.w	y_vel(a0)			;flying higher?
		bpl.s	.skipsound				;if not, don't do anim
		move.b	#AniIDTailsAni_SwimUp,anim(a0)		;otherwise, carry up animation
		rts
.swimtired:
		move.b	#AniIDTailsAni_SwimTired,anim(a0)
		rts
.swimcarry:
		move.b	#AniIDTailsAni_SwimCarry,anim(a0)
		rts
;custom "instashield" for sonic

Sonic_InstaShield:
	tst.w	(Demo_mode_flag).w	; is demo mode on?
	bne.w	rts_SonicInstaShield	; if yes, no move
	cmpi.b	#ObjID_Tails,(Sidekick+id).w ; does Tails exist
	bne.s	.skipupchk			;if not, don't care about up
	btst	#button_up,(Ctrl_1_Held_Logical).w	; is up being pressed?
	bne.w	rts_SonicInstaShield			; if yes, don't perform move, air assist tails
.skipupchk:
	;unused timer check, was used at one point
	;tst.w	(Two_player_mode).w	;2 player mode?
	;bne.s	.skiptimercheck		;if yes, don't use the timer to stop use of ability
	;tst.b	(Update_HUD_timer).w	; has Sonic reached the end of the act?
	;beq.w	rts_SonicInstaShield		; if yes, don't use move
.skiptimercheck:
		cmpi.b	#1,(Tails_carrying_Sonic).w		;carrying sonic?
		beq.s	rts_SonicInstaShield				;if yes, don't perform instashield/super
		cmpi.b	#1,double_jump_flag(a0)	;already did it?
		beq.w	rts_SonicInstaShield	;if yes, don't
		btst	#2,status(a0)		; sonic is rolling?
		beq.w	rts_SonicInstaShield		;if not, don't do move
		move.b	(Ctrl_1_Press_Logical).w,d0
		andi.b	#button_B_mask|button_C_mask|button_A_mask,d0 ; is A, B or C pressed?
		beq.s	rts_SonicInstaShield		;if not, don't do move
		;turn super sonic
		tst.b	(Super_Sonic_flag).w	; is Sonic already Super?
		bne.s	.skipsuper		; if yes, don't go super
		cmpi.b	#7,(Emerald_count).w	; does Sonic have exactly 7 emeralds?
		bne.s	.skipsuper		; if not, don't go super
		cmpi.w	#50,(Ring_count).w	; does Sonic have at least 50 rings?
		blo.w	.skipsuper	;if not, don't go super
	; fixes a bug where the player can get stuck if transforming at the end of a level
	tst.b	(Update_HUD_timer).w	; has Sonic reached the end of the act?
	beq.s	.skipsuper		; if yes, don't go super
		jmp	Sonic_CheckGoSuper	;otherwise, turning into Super Sonic
	.skipsuper:
		cmpi.b	#ObjID_Knuckles,id(a0)	; is this Knuckles?
		bne.w	.doinstashield
		jmp	Knuckles_BeginGlide
.doinstashield:
		move.b	#1,double_jump_flag(a0)
		move.b	#AniIDSonAni_InstaShield,anim(a0)
	move.b	#SndID_SpikeSwitch,d0 ; play the spike switch sound
	jsr	PlaySound
rts_SonicInstaShield:
		rts

Tails_CarrySonic:	;code copied from obj7F, one of vines in mystic cave zone
	cmpi.b	#4,routine(a1)	;is sonic alive?
	bhs.w	.stopcarryingsonic		;if not, stop carrying sonic

	tst.w	(Debug_placement_mode).w		;debug used?
	bne.w	.stopcarryingsonic		;if yes, stop carrying sonic

	tst.b	(WindTunnel_flag).w	;wind tunnel active?
	bne.w	.stopcarryingsonic		;if yes, stop carrying sonic

	tst.b	obj_control(a1)	;controlled by objects?
	bmi.w	.stopcarryingsonic		;if yes, stop carrying sonic

	tst.b	double_jump_flag(a1)	;already started mid air ability?
	bne.w	.stopcarryingsonic	;if yes, don't carry sonic

	tst.b	spindash_flag(a1)	;already started spindash?
	bne.w	.stopcarryingsonic	;if yes, don't carry sonic


	tst.b	(Tails_carrying_Sonic).w	;carrying sonic?
	bne.s	.chkdistance		;if yes, check distance between the two with old parameters

;different behavior when first grabbed, stricter
	move.w	x_pos(a1),d0
	sub.w	x_pos(a0),d0
	addi.w	#$C,d0
	cmpi.w	#$18,d0
	bhs.w	.stopcarryingsonic
	move.w	y_pos(a1),d1
	sub.w	y_pos(a0),d1
	subi.w	#$1E,d1		;30
	cmpi.w	#$10,d1		;16
	bhs.w	.stopcarryingsonic
	bra.s	.leftorright
.chkdistance:
;old behavior when already grabbed
	btst	#status.player.in_air,status(a1)	;is sonic airborne?
	beq.w	.stopcarryingsonic	;if he isn't make sure to cancel

	btst	#status.player.on_object,status(a1)	;is sonic on an object?
	bne.w	.stopcarryingsonic	;if he is make sure to cancel

	move.w	x_pos(a1),d0
	sub.w	x_pos(a0),d0
	addi.w	#$C,d0
	cmpi.w	#$18,d0
	bhs.w	.bumpandstopcarryingsonic
	move.w	y_pos(a1),d1
	sub.w	y_pos(a0),d1
	subi.w	#$19,d1		;25
	cmpi.w	#$D,d1		;13
	bhs.w	.stopcarryingsonic

.leftorright:
	;face left or right
	btst	#0,status(a0)		;tails facing left?
	bne.s	.notleft		;if not, don't face left
	bclr	#0,status(a1)		;try to copy facing left/right
	bra.s	.afterdirections
.notleft:
	bset	#0,status(a1)		;try to copy facing left/right
.afterdirections:
	;be airborne
	btst	#1,status(a0)		;tails in the air?
	bne.s	.notairborne		;if not, don't be airborne
	bclr	#1,status(a1)		;try to copy being in the air
	bra.s	.afteraircheck
.notairborne:
	bset	#1,status(a1)		;try to copy being in the air
.afteraircheck:
	clr.w	x_vel(a1)
	clr.w	y_vel(a1)
	clr.w	inertia(a1)
	move.w	x_pos(a0),x_pos(a1)
	move.w	y_pos(a0),y_pos(a1)
	move.w	x_vel(a0),x_vel(a1)	;velocity
	move.w	y_vel(a0),y_vel(a1)
	addi.w	#$1D,y_pos(a1)	;30		; the 3 numbers edited here may be where on y axis tails should hold sonic
	move.b	#AniIDSonAni_HangFromTails,anim(a1)
	move.b	#1,(Tails_carrying_Sonic).w
	move.b	#0,(Tails_CPU_jumping).w
	btst	#button_down,(Ctrl_1_Press_Logical).w	; is down being pressed?
	beq.s	.end			; if not, branch
	move.b	#AniIDSonAni_Roll,anim(a1)
	move.b	#AniIDSonAni_Roll,anim(a0)
	bra.s	.stopcarryingsonic
.bumpandstopcarryingsonic:
	move.w	#-$100,y_vel(a1)
.stopcarryingsonic:
	move.b	#0,(Tails_carrying_Sonic).w
		rts
.end:
		rts