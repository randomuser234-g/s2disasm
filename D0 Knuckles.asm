; ===========================================================================
; ----------------------------------------------------------------------------
; Object D0 - Knuckles
; ----------------------------------------------------------------------------
ObjD0:
	;note this was helpful and used
	;Port Knuckles into Sonic 2
	;(Original guide by MainMemory)
	;(Rewrite, additional steps and custom assets by Painto)
	;https://info.sonicretro.org/SCHG_How-to:Port_Knuckles_into_Sonic_2
	; a0=character
	tst.w	(Debug_placement_mode).w	; is debug mode being used?
	beq.s	objD0_Normal			; if not, branch
	jmp	(DebugMode).l
; ---------------------------------------------------------------------------
; locKnuckles_19F5C:
objD0_Normal:
	moveq	#0,d0
	move.b	routine(a0),d0
	move.w	objD0_Index(pc,d0.w),d1
	jmp	objD0_Index(pc,d1.w)
; ===========================================================================
; off_19F6A: objD0_States:
objD0_Index:	offsetTable
		offsetTableEntry.w objD0_Init		;  0
		offsetTableEntry.w objD0_Control	;  2
		offsetTableEntry.w objD0_Hurt		;  4
		offsetTableEntry.w objD0_Dead		;  6
		offsetTableEntry.w objD0_Gone		;  8
		offsetTableEntry.w objD0_Respawning	; $A
; ===========================================================================
; locKnuckles_19F76: Obj_01_Sub_0: objD0_Main:
objD0_Init:
	addq.b	#2,routine(a0)	; => objD0_Control
	move.b	#$13,y_radius(a0) ; this sets Knuckles' collision height (2*pixels)
	move.b	#9,x_radius(a0)
	move.l	#MapUnc_Knuckles,mappings(a0)
	move.b	#2,priority(a0)
	move.b	#$18,width_pixels(a0)
	move.b	#1<<render_flags.level_fg,render_flags(a0)
	move.w	#$600,(Sonic_top_speed).w	; set Sonic's top speed
	move.w	#$C,(Sonic_acceleration).w	; set Sonic's acceleration
	move.w	#$80,(Sonic_deceleration).w	; set Sonic's deceleration
	tst.b	(Last_star_pole_hit).w
	bne.s	objD0_Init_Continued
	; only happens when not starting at a checkpoint:
	move.w	#make_art_tile(ArtTile_ArtUnc_Sonic,0,0),art_tile(a0)
	jsr	Adjust2PArtPointer
	move.b	#$C,top_solid_bit(a0)
	move.b	#$D,lrb_solid_bit(a0)
	move.w	x_pos(a0),(Saved_x_pos).w
	move.w	y_pos(a0),(Saved_y_pos).w
	move.w	art_tile(a0),(Saved_art_tile).w
	move.w	top_solid_bit(a0),(Saved_Solid_bits).w

objD0_Init_Continued:
	move.b	#0,flips_remaining(a0)
	move.b	#4,flip_speed(a0)
	move.b	#0,(Super_Sonic_flag).w
	move.b	#30,air_left(a0)
	subi.w	#$20,x_pos(a0)
	addi_.w	#4,y_pos(a0)
	move.w	#0,(Sonic_Pos_Record_Index).w

	move.w	#$3F,d2
-	bsr.w	Knuckles_RecordPos
	subq.w	#4,a1
	move.l	#0,(a1)
	dbf	d2,-

	addi.w	#$20,x_pos(a0)
	subi_.w	#4,y_pos(a0)

; ---------------------------------------------------------------------------
; Normal state for Knuckles
; ---------------------------------------------------------------------------
; locKnuckles_1A030: Obj_01_Sub_2:
objD0_Control:
	tst.w	(Debug_mode_flag).w	; is debug cheat enabled?
	beq.s	+			; if not, branch
	btst	#button_B,(Ctrl_1_Press).w	; is button B pressed?
	beq.s	+			; if not, branch
	move.w	#1,(Debug_placement_mode).w	; change Sonic into a ring/item
	clr.b	(Control_Locked).w		; unlock control
	rts
; -----------------------------------------------------------------------
+	tst.b	(Control_Locked).w	; are controls locked?
	bne.s	+			; if yes, branch
	move.w	(Ctrl_1).w,(Ctrl_1_Logical).w	; copy new held buttons, to enable joypad control
+
	btst	#0,obj_control(a0)	; is Sonic interacting with another object that holds him in place or controls his movement somehow?
	beq.s	+
	move.b	#0,double_jump_flag(a0)
	bra.s	++			; if yes, branch to skip Sonic's control
+		
	moveq	#0,d0
	move.b	status(a0),d0
	andi.w	#1<<status.player.in_air|1<<status.player.rolling,d0	; %0000 %0110
	move.w	objD0_Modes(pc,d0.w),d1
	jsr	objD0_Modes(pc,d1.w)	; run Sonic's movement control code
+
	cmpi.w	#-$100,(Camera_Min_Y_pos).w	; is vertical wrapping enabled?
	bne.s	+				; if not, branch
	andi.w	#$7FF,y_pos(a0) 		; perform wrapping of Sonic's y position
+
	bsr.s	Knuckles_Display
	jsr	Sonic_Super
	bsr.w	Knuckles_RecordPos
	bsr.w	Knuckles_Water
	move.b	(Primary_Angle).w,next_tilt(a0)
	move.b	(Secondary_Angle).w,tilt(a0)
	tst.b	(WindTunnel_flag).w
	beq.s	+
	tst.b	anim(a0)
	bne.s	+
	move.b	prev_anim(a0),anim(a0)
+
	bsr.w	Knuckles_Animate
	tst.b	obj_control(a0)
	bmi.s	+
	jsr	(TouchResponse).l
+
	bra.w	LoadKnucklesDynPLC

; ===========================================================================
; secondary states under state objD0_Control
; off_1A0BE:
objD0_Modes:	offsetTable
		offsetTableEntry.w objD0_MdNormal_Checks	; 0 - not airborne or rolling
		offsetTableEntry.w objD0_MdAir			; 2 - airborne
		offsetTableEntry.w objD0_MdRoll			; 4 - rolling
		offsetTableEntry.w objD0_MdJump			; 6 - jumping
; ===========================================================================

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1A0C6:
Knuckles_Display:
	move.w	invulnerable_time(a0),d0
	beq.s	objD0_Display
	subq.w	#1,invulnerable_time(a0)
	lsr.w	#3,d0
	bcc.s	objD0_ChkInvin
; locKnuckles_1A0D4:
objD0_Display:
	jsr	(DisplaySprite).l
; locKnuckles_1A0DA:
objD0_ChkInvin:		; Checks if invincibility has expired and disables it if it has.
	btst	#status_secondary.invincible,status_secondary(a0)
	beq.s	objD0_ChkShoes
	tst.w	invincibility_time(a0)
	beq.s	objD0_ChkShoes	; If there wasn't any time left, that means we're in Super Sonic mode.
	subq.w	#1,invincibility_time(a0)
	bne.s	objD0_ChkShoes
	tst.b	(Current_Boss_ID).w	; Don't change music if in a boss fight
	bne.s	objD0_RmvInvin
	cmpi.b	#12,air_left(a0)	; Don't change music if drowning
	blo.s	objD0_RmvInvin
	move.w	(Level_Music).w,d0
	jsr	(PlayMusic).l
;locKnuckles_1A106:
objD0_RmvInvin:
	bclr	#status_secondary.invincible,status_secondary(a0)
; locKnuckles_1A10C:
objD0_ChkShoes:		; Checks if Speed Shoes have expired and disables them if they have.
	btst	#status_secondary.speed_shoes,status_secondary(a0)
	beq.s	objD0_ExitChk
	tst.w	speedshoes_time(a0)
	beq.s	objD0_ExitChk
	subq.w	#1,speedshoes_time(a0)
	bne.s	objD0_ExitChk
	move.w	#$600,(Sonic_top_speed).w
	move.w	#$C,(Sonic_acceleration).w
	move.w	#$80,(Sonic_deceleration).w
	tst.b	(Super_Sonic_flag).w
	beq.s	objD0_RmvSpeed
	move.w	#$A00,(Sonic_top_speed).w
	move.w	#$30,(Sonic_acceleration).w
	move.w	#$100,(Sonic_deceleration).w
; locKnuckles_1A14A:
objD0_RmvSpeed:
	bclr	#status_secondary.speed_shoes,status_secondary(a0)
	move.w	#MusID_SlowDown,d0	; Slow down tempo
	jmp	(PlayMusic).l
; ---------------------------------------------------------------------------
; returnKnuckles_1A15A:
objD0_ExitChk:
	rts
; End of subroutine Knuckles_Display

; ---------------------------------------------------------------------------
; Subroutine to record Sonic's previous positions for invincibility stars
; and input/status flags for Tails' AI to follow
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1A15C:
Knuckles_RecordPos:
	move.w	(Sonic_Pos_Record_Index).w,d0
	lea	(Sonic_Pos_Record_Buf).w,a1
	lea	(a1,d0.w),a1
	move.w	x_pos(a0),(a1)+
	move.w	y_pos(a0),(a1)+
	addq.b	#4,(Sonic_Pos_Record_Index+1).w

;added maps buffer for clone sonic
;added maps buffer for clone sonic
	cmpa.w	#MainCharacter,a0		;is knuckles the main character?	
	bne.s	.dontrecord				;if not, don't record into sonic's buffer

	lea	(Sonic_Maps_Record_Buf).w,a1
	lea	(a1,d0),a1
	move.b	mapping_frame(a0),(a1)+
	move.b	render_flags(a0),(a1)+

;end of maps buffer related
;character check, if not p1, no record stats for tails
	lea	(Sonic_Stat_Record_Buf).w,a1
	lea	(a1,d0.w),a1
	move.w	(Ctrl_1_Logical).w,(a1)+
	move.w	status(a0),(a1)+ ; Copies `status` AND the byte after it...
.dontrecord:
	rts
; End of subroutine Knuckles_RecordPos

; ---------------------------------------------------------------------------
; Subroutine for Sonic when he's underwater
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||
; locKnuckles_1A186:
Knuckles_Water:
	tst.b	(Water_flag).w	; does level have water?
	bne.s	objD0_InWater	; if yes, branch

returnKnuckles_1A18C:
	rts
; ---------------------------------------------------------------------------
; locKnuckles_1A18E:
objD0_InWater:
	move.w	(Water_Level_1).w,d0
	cmp.w	y_pos(a0),d0	; is Sonic above the water?
	bge.s	objD0_OutWater	; if yes, branch

	bset	#status.player.underwater,status(a0)	; set underwater flag
	bne.s	returnKnuckles_1A18C	; if already underwater, branch

	movea.l	a0,a1
	jsr	ResumeMusic
	move.b	#ObjID_SmallBubbles,(Sonic_BreathingBubbles+id).w ; load Obj0A (Sonic's breathing bubbles) at $FFFFD080
	move.b	#$81,(Sonic_BreathingBubbles+subtype).w
	move.l	a0,(Sonic_BreathingBubbles+obj0a_character).w
	btst	#status_secondary.speed_shoes,status_secondary(a0)	;sonic has speed shoes?
	bne.s	+							;if yes, don't be slowed by water
	move.w	#$300,(Sonic_top_speed).w
	move.w	#6,(Sonic_acceleration).w
	move.w	#$40,(Sonic_deceleration).w
	tst.b	(Super_Sonic_flag).w
	beq.s	+
	move.w	#$500,(Sonic_top_speed).w
	move.w	#$18,(Sonic_acceleration).w
	move.w	#$80,(Sonic_deceleration).w
+
	asr.w	x_vel(a0)
	asr.w	y_vel(a0)	; memory operands can only be shifted one bit at a time
	asr.w	y_vel(a0)
	beq.s	returnKnuckles_1A18C
	move.w	#(1<<8)|(0<<0),(Sonic_Dust+anim).w	; splash animation
	move.w	#SndID_Splash,d0	; splash sound
	jmp	(PlaySound).l
; ---------------------------------------------------------------------------
; locKnuckles_1A1FE:
objD0_OutWater:
	bclr	#status.player.underwater,status(a0) ; unset underwater flag
	beq.w	returnKnuckles_1A18C ; if already above water, branch

	movea.l	a0,a1
	jsr	ResumeMusic
	btst	#status_secondary.speed_shoes,status_secondary(a0)	;sonic has speed shoes?
	bne.s	.Sonic_OutWaterSkipSpeed					;if yes, don't change speed
	move.w	#$600,(Sonic_top_speed).w
	move.w	#$C,(Sonic_acceleration).w
	move.w	#$80,(Sonic_deceleration).w
.Sonic_OutWaterSkipSpeed:
	tst.b	(Super_Sonic_flag).w
	beq.s	+
	move.w	#$A00,(Sonic_top_speed).w
	move.w	#$30,(Sonic_acceleration).w
	move.w	#$100,(Sonic_deceleration).w
+
	cmpi.b	#4,routine(a0)	; is Sonic falling back from getting hurt?
	beq.s	+		; if yes, branch
	asl	y_vel(a0)
+
	tst.w	y_vel(a0)
	beq.w	returnKnuckles_1A18C
	move.w	#(1<<8)|(0<<0),(Sonic_Dust+anim).w	; splash animation
	movea.l	a0,a1
	jsr	ResumeMusic
	cmpi.w	#-$1000,y_vel(a0)
	bgt.s	+
	move.w	#-$1000,y_vel(a0)	; limit upward y velocity exiting the water
+
	move.w	#SndID_Splash,d0	; splash sound
	jmp	(PlaySound).l
; End of subroutine Knuckles_Water

; ===========================================================================
; ---------------------------------------------------------------------------
; Start of subroutine objD0_MdNormal
; Called if Sonic is neither airborne nor rolling this frame
; ---------------------------------------------------------------------------
; locKnuckles_1A26E:
objD0_MdNormal_Checks:
	; If Sonic has been waiting for a while, and is tapping his foot
	; impatiently, then make him blink once the player starts moving
	; again. Likewise, if he's been waiting for so long that he's laying
	; down, then make him play an animation of standing up.
	move.b	(Ctrl_1_Press_Logical).w,d0
	andi.b	#button_B_mask|button_C_mask|button_A_mask,d0
	bne.s	objD0_MdNormal
	cmpi.b	#ObjID_Knuckles,id(a0)			;is this knuckles?
	bne.s	returnKnuckles_1A2DE				;if yes, skip get up stuff
; ---------------------------------------------------------------------------
; locKnuckles_1A2B8:
objD0_MdNormal:
	bsr.w	Knuckles_CheckSpindash
	bsr.w	Knuckles_Jump
	bsr.w	Knuckles_SlopeResist
	bsr.w	Knuckles_Move
	bsr.w	Knuckles_Roll
	bsr.w	Knuckles_LevelBound
	jsr	(ObjectMove).l
	jsr	AnglePos
	bsr.w	Knuckles_SlopeRepel

returnKnuckles_1A2DE:
	rts
; End of subroutine objD0_MdNormal
; ===========================================================================
; Start of subroutine objD0_MdAir
; Called if Knuckles is airborne, but not in a ball (thus, probably not jumping)
; locKnuckles_1A2E0: objD0_MdJump
objD0_MdAir:
	tst.b	double_jump_flag(a0)		;doublejump active?
	beq.s	.notknux		;if not, branch
	jmp	objD0_MdAir_Gliding	;branch to knuckles gliding code
.notknux:
	bsr.w	Knuckles_JumpHeight
	bsr.w	Knuckles_ChgJumpDir
	bsr.w	Knuckles_LevelBound
	jsr	(ObjectMoveAndFall).l
	btst	#status.player.underwater,status(a0)	; is Sonic underwater?
	beq.s	+		; if not, branch
	subi.w	#$28,y_vel(a0)	; reduce gravity by $28 ($38-$28=$10)
+
	bsr.w	Knuckles_JumpAngle
	bsr.w	Knuckles_DoLevelCollision
	rts
; End of subroutine objD0_MdAir
; ===========================================================================
; Start of subroutine objD0_MdRoll
; Called if Sonic is in a ball, but not airborne (thus, probably rolling)
; locKnuckles_1A30A:
objD0_MdRoll:
	tst.b	pinball_mode(a0)
	bne.s	+
	bsr.w	Knuckles_Jump
+
	bsr.w	Knuckles_RollRepel
	bsr.w	Knuckles_RollSpeed
	bsr.w	Knuckles_LevelBound
	jsr	(ObjectMove).l
	jsr	AnglePos
	bsr.w	Knuckles_SlopeRepel
	rts
; End of subroutine objD0_MdRoll
; ===========================================================================
; Start of subroutine objD0_MdJump
; Called if Sonic is in a ball and airborne (he could be jumping but not necessarily)
; Notes: This is identical to objD0_MdAir, at least at this outer level.
;        Why they gave it a separate copy of the code, I don't know.
; locKnuckles_1A330: objD0_MdJump2:
objD0_MdJump:
	bsr.w	Knuckles_JumpHeight
	bsr.w	Knuckles_ChgJumpDir
	bsr.w	Knuckles_LevelBound
	jsr	(ObjectMoveAndFall).l
	btst	#status.player.underwater,status(a0)	; is Sonic underwater?
	beq.s	+		; if not, branch
	subi.w	#$28,y_vel(a0)	; reduce gravity by $28 ($38-$28=$10)
+
	bsr.w	Knuckles_JumpAngle
	bsr.w	Knuckles_DoLevelCollision
	rts
; End of subroutine objD0_MdJump

; ---------------------------------------------------------------------------
; Subroutine to make Knuckles walk/run
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1A35A:
Knuckles_Move:
	move.w	(Sonic_top_speed).w,d6
	move.w	(Sonic_acceleration).w,d5
	move.w	(Sonic_deceleration).w,d4
	_btst	#status_secondary.sliding,status_secondary(a0)
	_bne.w	objD0_Traction
	tst.w	move_lock(a0)
	bne.w	objD0_ResetScr
	btst	#button_left,(Ctrl_1_Held_Logical).w	; is left being pressed?
	beq.s	objD0_NotLeft			; if not, branch
	bsr.w	Knuckles_MoveLeft
; locKnuckles_1A382:
objD0_NotLeft:
	btst	#button_right,(Ctrl_1_Held_Logical).w	; is right being pressed?
	beq.s	objD0_NotRight			; if not, branch
	bsr.w	Knuckles_MoveRight
; locKnuckles_1A38E:
objD0_NotRight:
	move.b	angle(a0),d0
	addi.b	#$20,d0
	andi.b	#$C0,d0		; is Sonic on a slope?
	bne.w	objD0_ResetScr	; if yes, branch
	tst.w	inertia(a0)	; is Sonic moving?
	bne.w	objD0_ResetScr	; if yes, branch
	bclr	#status.player.pushing,status(a0)
	move.b	#AniIDSonAni_Wait,anim(a0)	; use "standing" animation
	btst	#status.player.on_object,status(a0)
	beq.w	Knuckles_Balance
	moveq	#0,d0
	move.b	interact(a0),d0
    if object_size=$40
	lsl.w	#object_size_bits,d0
    else
	mulu.w	#object_size,d0
    endif
	lea	(Object_RAM).w,a1 ; a1=character
	lea	(a1,d0.w),a1 ; a1=object
	_btst	#status.npc.no_balancing,status(a1)
	_bne.w	Knuckles_Lookup
	moveq	#0,d1
	move.b	width_pixels(a1),d1
	move.w	d1,d2
	add.w	d2,d2
	subq.w	#2,d2
	add.w	x_pos(a0),d1
	sub.w	x_pos(a1),d1
	cmpi.w	#4,d1
	blt.s	Knuckles_BalanceOnObjLeft
	cmp.w	d2,d1
	bge.s	Knuckles_BalanceOnObjRight
	bra.s	Knuckles_Lookup
; ---------------------------------------------------------------------------
; balancing checks for Tails
; loc_1C142:
Knuckles_Balance:
	jsr	(ChkFloorEdge).l
	cmpi.w	#$C,d1
	blt.s	Knuckles_Lookup
	cmpi.b	#3,next_tilt(a0)
	bne.s	Knuckles_BalanceLeft
; loc_1C156:
Knuckles_BalanceOnObjRight:
	bclr	#status.player.x_flip,status(a0)
	bra.s	Knuckles_BalanceDone
; ---------------------------------------------------------------------------
; loc_1C15E:
Knuckles_BalanceLeft:
	cmpi.b	#3,tilt(a0)
	bne.s	Knuckles_Lookup
; loc_1C166:
Knuckles_BalanceOnObjLeft:
	bset	#status.player.x_flip,status(a0)
; loc_1C16C:
Knuckles_BalanceDone:
	move.b	#AniIDSonAni_Balance,anim(a0)
	bra.s	objD0_ResetScr
; ---------------------------------------------------------------------------
; locKnuckles_1A584:
Knuckles_Lookup:
	btst	#button_up,(Ctrl_1_Held_Logical).w	; is up being pressed?
	beq.s	Knuckles_Duck			; if not, branch
	move.b	#AniIDSonAni_LookUp,anim(a0)			; use "looking up" animation
	addq.w	#1,(Sonic_Look_delay_counter).w
	cmpi.w	#$78,(Sonic_Look_delay_counter).w
	blo.s	objD0_ResetScr_Part2
	move.w	#$78,(Sonic_Look_delay_counter).w
	cmpi.w	#$C8,(Camera_Y_pos_bias).w
	beq.s	objD0_UpdateSpeedOnGround
	addq.w	#2,(Camera_Y_pos_bias).w
	bra.s	objD0_UpdateSpeedOnGround
; ---------------------------------------------------------------------------
; locKnuckles_1A5B2:
Knuckles_Duck:
	btst	#button_down,(Ctrl_1_Held_Logical).w	; is down being pressed?
	beq.s	objD0_ResetScr			; if not, branch
	move.b	#AniIDSonAni_Duck,anim(a0)			; use "ducking" animation
	addq.w	#1,(Sonic_Look_delay_counter).w
	cmpi.w	#$78,(Sonic_Look_delay_counter).w
	blo.s	objD0_ResetScr_Part2
	move.w	#$78,(Sonic_Look_delay_counter).w
	cmpi.w	#8,(Camera_Y_pos_bias).w
	beq.s	objD0_UpdateSpeedOnGround
	subq.w	#2,(Camera_Y_pos_bias).w
	bra.s	objD0_UpdateSpeedOnGround

; ===========================================================================
; moves the screen back to its normal position after looking up or down
; locKnuckles_1A5E0:
objD0_ResetScr:
	move.w	#0,(Sonic_Look_delay_counter).w
; locKnuckles_1A5E6:
objD0_ResetScr_Part2:
	cmpi.w	#(screen_height/2)-16,(Camera_Y_pos_bias).w	; is screen in its default position?
	beq.s	objD0_UpdateSpeedOnGround	; if yes, branch.
	bhs.s	+				; depending on the sign of the difference,
	addq.w	#4,(Camera_Y_pos_bias).w	; either add 2
+	subq.w	#2,(Camera_Y_pos_bias).w	; or subtract 2

; ---------------------------------------------------------------------------
; updates Sonic's speed on the ground
; ---------------------------------------------------------------------------
; sub_1A5F8:
objD0_UpdateSpeedOnGround:
	tst.b	(Super_Sonic_flag).w
	beq.w	+
	move.w	#$C,d5
+
	move.b	(Ctrl_1_Held_Logical).w,d0
	andi.b	#button_left_mask|button_right_mask,d0 ; is left/right pressed?
	bne.s	objD0_Traction	; if yes, branch
	move.w	inertia(a0),d0
	beq.s	objD0_Traction
	bmi.s	objD0_SettleLeft

; slow down when facing right and not pressing a direction
; objD0_SettleRight:
	sub.w	d5,d0
	bcc.s	+
	move.w	#0,d0
+
	move.w	d0,inertia(a0)
	bra.s	objD0_Traction
; ---------------------------------------------------------------------------
; slow down when facing left and not pressing a direction
; locKnuckles_1A624:
objD0_SettleLeft:
	add.w	d5,d0
	bcc.s	+
	move.w	#0,d0
+
	move.w	d0,inertia(a0)

; increase or decrease speed on the ground
; locKnuckles_1A630:
objD0_Traction:
	move.b	angle(a0),d0
	jsr	(CalcSine).l
	muls.w	inertia(a0),d1
	asr.l	#8,d1
	move.w	d1,x_vel(a0)
	muls.w	inertia(a0),d0
	asr.l	#8,d0
	move.w	d0,y_vel(a0)

; stops Sonic from running through walls that meet the ground
; locKnuckles_1A64E:
objD0_CheckWallsOnGround:
	move.b	angle(a0),d0
	addi.b	#$40,d0
	bmi.s	returnKnuckles_1A6BE
	move.b	#$40,d1			; Rotate 90 degrees clockwise
	tst.w	inertia(a0)		; Check inertia
	beq.s	returnKnuckles_1A6BE	; If not moving, don't do anything
	bmi.s	+				; If negative, branch
	neg.w	d1				; Otherwise, we want to rotate counterclockwise
+
	move.b	angle(a0),d0
	add.b	d1,d0
	move.w	d0,-(sp)
	jsr	CalcRoomInFront
	move.w	(sp)+,d0
	tst.w	d1
	bpl.s	returnKnuckles_1A6BE
	asl.w	#8,d1
	addi.b	#$20,d0
	andi.b	#$C0,d0
	beq.s	locKnuckles_1A6BA
	cmpi.b	#$40,d0
	beq.s	locKnuckles_1A6A8
	cmpi.b	#$80,d0
	beq.s	locKnuckles_1A6A2
	add.w	d1,x_vel(a0)
	bset	#status.player.pushing,status(a0)
	move.w	#0,inertia(a0)
	rts
; ---------------------------------------------------------------------------
locKnuckles_1A6A2:
	sub.w	d1,y_vel(a0)
	rts
; ---------------------------------------------------------------------------
locKnuckles_1A6A8:
	sub.w	d1,x_vel(a0)
	bset	#status.player.pushing,status(a0)
	move.w	#0,inertia(a0)
	rts
; ---------------------------------------------------------------------------
locKnuckles_1A6BA:
	add.w	d1,y_vel(a0)

returnKnuckles_1A6BE:
	rts
; End of subroutine Knuckles_Move


; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1A6C0:
Knuckles_MoveLeft:
	move.w	inertia(a0),d0
	beq.s	+
	bpl.s	Knuckles_TurnLeft ; if Sonic is already moving to the right, branch
+
	bset	#status.player.x_flip,status(a0)
	bne.s	+
	bclr	#status.player.pushing,status(a0)
	move.b	#AniIDSonAni_Run,prev_anim(a0)	; force walking animation to restart if it's already in-progress
+
	sub.w	d5,d0	; add acceleration to the left
	move.w	d6,d1
	neg.w	d1
	cmp.w	d1,d0	; compare new speed with top speed
	bgt.s	+	; if new speed is less than the maximum, branch
	add.w	d5,d0	; remove this frame's acceleration change
	cmp.w	d1,d0	; compare speed with top speed
	ble.s	+	; if speed was already greater than the maximum, branch
	move.w	d1,d0	; limit speed on ground going left
+
	move.w	d0,inertia(a0)
	move.b	#AniIDSonAni_Walk,anim(a0)	; use walking animation
	rts
; ---------------------------------------------------------------------------
; locKnuckles_1A6FA:
Knuckles_TurnLeft:
	sub.w	d4,d0
	bcc.s	+
	move.w	#-$80,d0
+
	move.w	d0,inertia(a0)
    if fixBugs
	move.b	angle(a0),d1
	addi.b	#$20,d1
	andi.b	#$C0,d1
    else
	; These three instructions partially overwrite the inertia value in
	; 'd0'! This causes the character to trigger their skidding
	; animation at different speeds depending on whether they're going
	; right or left. To fix this, make these instructions use 'd1'
	; instead.
	move.b	angle(a0),d0
	addi.b	#$20,d0
	andi.b	#$C0,d0
    endif
	bne.s	returnKnuckles_1A744
	cmpi.w	#$400,d0
	blt.s	returnKnuckles_1A744
	move.b	#AniIDSonAni_Stop,anim(a0)	; use "stopping" animation
	bclr	#status.player.x_flip,status(a0)
	move.w	#SndID_Skidding,d0
	jsr	(PlaySound).l
	cmpi.b	#12,air_left(a0)
	blo.s	returnKnuckles_1A744	; if he's drowning, branch to not make dust
	move.b	#6,(Sonic_Dust+routine).w
	move.b	#$15,(Sonic_Dust+mapping_frame).w

returnKnuckles_1A744:
	rts
; End of subroutine Knuckles_MoveLeft


; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1A746:
Knuckles_MoveRight:
	move.w	inertia(a0),d0
	bmi.s	Knuckles_TurnRight	; if Sonic is already moving to the left, branch
	bclr	#status.player.x_flip,status(a0)
	beq.s	+
	bclr	#status.player.pushing,status(a0)
	move.b	#AniIDSonAni_Run,prev_anim(a0)	; force walking animation to restart if it's already in-progress
+
	add.w	d5,d0	; add acceleration to the right
	cmp.w	d6,d0	; compare new speed with top speed
	blt.s	+	; if new speed is less than the maximum, branch
	sub.w	d5,d0	; remove this frame's acceleration change
	cmp.w	d6,d0	; compare speed with top speed
	bge.s	+	; if speed was already greater than the maximum, branch
	move.w	d6,d0	; limit speed on ground going right
+
	move.w	d0,inertia(a0)
	move.b	#AniIDSonAni_Walk,anim(a0)	; use walking animation
	rts
; ---------------------------------------------------------------------------
; locKnuckles_1A77A:
Knuckles_TurnRight:
	add.w	d4,d0
	bcc.s	+
	move.w	#$80,d0
+
	move.w	d0,inertia(a0)
    if fixBugs
	move.b	angle(a0),d1
	addi.b	#$20,d1
	andi.b	#$C0,d1
    else
	; These three instructions partially overwrite the inertia value in
	; 'd0'! This causes the character to trigger their skidding
	; animation at different speeds depending on whether they're going
	; right or left. To fix this, make these instructions use 'd1'
	; instead.
	move.b	angle(a0),d0
	addi.b	#$20,d0
	andi.b	#$C0,d0
    endif
	bne.s	returnKnuckles_1A7C4
	cmpi.w	#-$400,d0
	bgt.s	returnKnuckles_1A7C4
	move.b	#AniIDSonAni_Stop,anim(a0)	; use "stopping" animation
	bset	#status.player.x_flip,status(a0)
	move.w	#SndID_Skidding,d0	; use "stopping" sound
	jsr	(PlaySound).l
	cmpi.b	#12,air_left(a0)
	blo.s	returnKnuckles_1A7C4	; if he's drowning, branch to not make dust
	move.b	#6,(Sonic_Dust+routine).w
	move.b	#$15,(Sonic_Dust+mapping_frame).w

returnKnuckles_1A7C4:
	rts
; End of subroutine Knuckles_MoveRight

; ---------------------------------------------------------------------------
; Subroutine to change Sonic's speed as he rolls
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1A7C6:
Knuckles_RollSpeed:
	move.w	(Sonic_top_speed).w,d6
	asl.w	#1,d6

	;Fix bugs relating to Super Sonic
	;(Original guide by MoDule) additional fixes by Shadow05
	;https://info.sonicretro.org/SCHG_How-to:Fix_bugs_relating_to_Super_Sonic
	moveq	#6,d5	; natural roll deceleration = 1/2 normal acceleration
	;fix to prevent super sonic from decelerating too quickly
	;same change done to tails' roll

	move.w	#$20,d4	; controlled roll deceleration... interestingly,
			; this should be Sonic_deceleration/4 according to Tails_RollSpeed,
			; which means Sonic is much better than Tails at slowing down his rolling when he's underwater
	_btst	#status_secondary.sliding,status_secondary(a0)
	_bne.w	objD0_Roll_ResetScr
	tst.w	move_lock(a0)
	bne.s	Knuckles_ApplyRollSpeed
	btst	#button_left,(Ctrl_1_Held_Logical).w	; is left being pressed?
	beq.s	+				; if not, branch
	bsr.w	Knuckles_RollLeft
+
	btst	#button_right,(Ctrl_1_Held_Logical).w	; is right being pressed?
	beq.s	Knuckles_ApplyRollSpeed		; if not, branch
	bsr.w	Knuckles_RollRight

; locKnuckles_1A7FC:
Knuckles_ApplyRollSpeed:
	move.w	inertia(a0),d0
	beq.s	Knuckles_CheckRollStop
	bmi.s	Knuckles_ApplyRollSpeedLeft

; Knuckles_ApplyRollSpeedRight:
	sub.w	d5,d0
	bcc.s	+
	move.w	#0,d0
+
	move.w	d0,inertia(a0)
	bra.s	Knuckles_CheckRollStop
; ---------------------------------------------------------------------------
; locKnuckles_1A812:
Knuckles_ApplyRollSpeedLeft:
	add.w	d5,d0
	bcc.s	+
	move.w	#0,d0
+
	move.w	d0,inertia(a0)

; locKnuckles_1A81E:
Knuckles_CheckRollStop:
	tst.w	inertia(a0)
	bne.s	objD0_Roll_ResetScr
	tst.b	pinball_mode(a0) ; note: the spindash flag has a different meaning when Sonic's already rolling -- it's used to mean he's not allowed to stop rolling
	bne.s	Knuckles_KeepRolling
	bclr	#status.player.rolling,status(a0)
	move.b	#$13,y_radius(a0)
	move.b	#9,x_radius(a0)
	move.b	#AniIDSonAni_Wait,anim(a0)
	subq.w	#5,y_pos(a0)
	bra.s	objD0_Roll_ResetScr

; ---------------------------------------------------------------------------
; magically gives Sonic an extra push if he's going to stop rolling where it's not allowed
; (such as in an S-curve in HTZ or a stopper chamber in CNZ)
; locKnuckles_1A848:
Knuckles_KeepRolling:
	move.w	#$400,inertia(a0)
	btst	#status.player.x_flip,status(a0)
	beq.s	objD0_Roll_ResetScr
	neg.w	inertia(a0)

; resets the screen to normal while rolling, like objD0_ResetScr
; locKnuckles_1A85A:
objD0_Roll_ResetScr:
	cmpi.w	#(screen_height/2)-16,(Camera_Y_pos_bias).w	; is screen in its default position?
	beq.s	Knuckles_SetRollSpeeds		; if yes, branch
	bhs.s	+				; depending on the sign of the difference,
	addq.w	#4,(Camera_Y_pos_bias).w	; either add 2
+	subq.w	#2,(Camera_Y_pos_bias).w	; or subtract 2

; locKnuckles_1A86C:
Knuckles_SetRollSpeeds:
	move.b	angle(a0),d0
	jsr	(CalcSine).l
	muls.w	inertia(a0),d0
	asr.l	#8,d0
	move.w	d0,y_vel(a0)	; set y velocity based on $14 and angle
	muls.w	inertia(a0),d1
	asr.l	#8,d1
	cmpi.w	#$1000,d1
	ble.s	+
	move.w	#$1000,d1	; limit Sonic's speed rolling right
+
	cmpi.w	#-$1000,d1
	bge.s	+
	move.w	#-$1000,d1	; limit Sonic's speed rolling left
+
	move.w	d1,x_vel(a0)	; set x velocity based on $14 and angle
	bra.w	objD0_CheckWallsOnGround
; End of function Knuckles_RollSpeed


; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


; locKnuckles_1A8A2:
Knuckles_RollLeft:
	move.w	inertia(a0),d0
	beq.s	+
	bpl.s	Knuckles_BrakeRollingRight
+
	bset	#status.player.x_flip,status(a0)
	move.b	#AniIDSonAni_Roll,anim(a0)	; use "rolling" animation
	rts
; ---------------------------------------------------------------------------
; locKnuckles_1A8B8:
Knuckles_BrakeRollingRight:
	sub.w	d4,d0	; reduce rightward rolling speed
	bcc.s	+
	move.w	#-$80,d0
+
	move.w	d0,inertia(a0)
	rts
; End of function Knuckles_RollLeft


; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


; locKnuckles_1A8C6:
Knuckles_RollRight:
	move.w	inertia(a0),d0
	bmi.s	Knuckles_BrakeRollingLeft
	bclr	#status.player.x_flip,status(a0)
	move.b	#AniIDSonAni_Roll,anim(a0)	; use "rolling" animation
	rts
; ---------------------------------------------------------------------------
; locKnuckles_1A8DA:
Knuckles_BrakeRollingLeft:
	add.w	d4,d0	; reduce leftward rolling speed
	bcc.s	+
	move.w	#$80,d0
+
	move.w	d0,inertia(a0)
	rts
; End of subroutine Knuckles_RollRight


; ---------------------------------------------------------------------------
; Subroutine for moving Sonic left or right when he's in the air
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1A8E8:
Knuckles_ChgJumpDir:
	move.w	(Sonic_top_speed).w,d6
	move.w	(Sonic_acceleration).w,d5
	asl.w	#1,d5
	btst	#status.player.rolljumping,status(a0)	; did Sonic jump from rolling?
	bne.s	objD0_Jump_ResetScr			; if yes, branch to skip midair control
	move.w	x_vel(a0),d0
	btst	#button_left,(Ctrl_1_Held_Logical).w
	beq.s	+	; if not holding left, branch

	bset	#status.player.x_flip,status(a0)
	sub.w	d5,d0	; add acceleration to the left
	move.w	d6,d1
	neg.w	d1
	cmp.w	d1,d0	; compare new speed with top speed
	bgt.s	+	; if new speed is less than the maximum, branch
	;air speed cap removed, code based on KIS2
	tst.w	(Demo_mode_flag).w
	bne.w	.demo
	add.w	d5,d0
	cmp.w	d1,d0
	ble.s	+

.demo:
	move.w	d1,d0	; limit speed in air going left, even if Sonic was already going faster (speed limit/cap)
+
	btst	#button_right,(Ctrl_1_Held_Logical).w
	beq.s	+	; if not holding right, branch

	bclr	#status.player.x_flip,status(a0)
	add.w	d5,d0	; accelerate right in the air
	cmp.w	d6,d0	; compare new speed with top speed
	blt.s	+	; if new speed is less than the maximum, branch
	;air speed cap removed, code based on KIS2
	tst.w	(Demo_mode_flag).w
	bne.w	.demo2
	sub.w	d5,d0
	cmp.w	d6,d0
	bge.s	+

.demo2:
	move.w	d6,d0	; limit speed in air going right, even if Sonic was already going faster (speed limit/cap)
; objD0_JumpMove:
+	move.w	d0,x_vel(a0)

; locKnuckles_1A932: objD0_ResetScr2:
objD0_Jump_ResetScr:
	cmpi.w	#(screen_height/2)-16,(Camera_Y_pos_bias).w	; is screen in its default position?
	beq.s	Knuckles_JumpPeakDecelerate	; if yes, branch
	bhs.s	+				; depending on the sign of the difference,
	addq.w	#4,(Camera_Y_pos_bias).w	; either add 2
+	subq.w	#2,(Camera_Y_pos_bias).w	; or subtract 2

; locKnuckles_1A944:
Knuckles_JumpPeakDecelerate:
	cmpi.w	#-$400,y_vel(a0)	; is Sonic moving faster than -$400 upwards?
	blo.s	returnKnuckles_1A972		; if yes, return
	move.w	x_vel(a0),d0
	move.w	d0,d1
	asr.w	#5,d1		; d1 = x_velocity / 32
	beq.s	returnKnuckles_1A972	; return if d1 is 0
	bmi.s	Knuckles_JumpPeakDecelerateLeft	; branch if moving left

; Knuckles_JumpPeakDecelerateRight:
	sub.w	d1,d0	; reduce x velocity by d1
	bcc.s	+
	move.w	#0,d0
+
	move.w	d0,x_vel(a0)
	rts
;-------------------------------------------------------------
; locKnuckles_1A966:
Knuckles_JumpPeakDecelerateLeft:
	sub.w	d1,d0	; reduce x velocity by d1
	bcs.s	+
	move.w	#0,d0
+
	move.w	d0,x_vel(a0)

returnKnuckles_1A972:
	rts
; End of subroutine Knuckles_ChgJumpDir
; ===========================================================================

; ---------------------------------------------------------------------------
; Subroutine to prevent Sonic from leaving the boundaries of a level
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1A974:
Knuckles_LevelBound:
	move.l	x_pos(a0),d1
	move.w	x_vel(a0),d0
	ext.l	d0
	asl.l	#8,d0
	add.l	d0,d1
	swap	d1
	move.w	(Camera_Min_X_pos).w,d0
	addi.w	#$10,d0
	cmp.w	d1,d0			; has Sonic touched the left boundary?
	bhi.s	Knuckles_Boundary_Sides	; if yes, branch
	move.w	(Camera_Max_X_pos).w,d0
	addi.w	#screen_width-24,d0		; screen width - Sonic's width_pixels
	tst.b	(Current_Boss_ID).w
	bne.s	+
	addi.w	#$40,d0
+
	cmp.w	d1,d0			; has Sonic touched the right boundary?
	bls.s	Knuckles_Boundary_Sides	; if yes, branch

; locKnuckles_1A9A6:
Knuckles_Boundary_CheckBottom:
	move.w	(Camera_Max_Y_pos).w,d0
    if fixBugs
	; The original code does not consider that the camera boundary
	; may be in the middle of lowering itself, which is why going
	; down the S-tunnel in Green Hill Zone Act 1 fast enough can
	; kill Sonic.
	move.w	(Camera_Max_Y_pos_target).w,d1
	cmp.w	d0,d1
	blo.s	.skip
	move.w	d1,d0
.skip:
    endif
	addi.w	#screen_height,d0
	cmp.w	y_pos(a0),d0		; has Sonic touched the bottom boundary?
	blt.s	Knuckles_Boundary_Bottom	; if yes, branch
	rts
; ---------------------------------------------------------------------------
Knuckles_Boundary_Bottom: ;;
    if fixBugs
	; a2 needs to be set here, otherwise KillCharacter
	; will access a dangling pointer!
	movea.l	a0,a2
    endif
	jmp	(KillCharacter).l	
; ===========================================================================

; locKnuckles_1A9BA:
Knuckles_Boundary_Sides:
	move.w	d0,x_pos(a0)
	move.w	#0,2+x_pos(a0) ; subpixel x
	move.w	#0,x_vel(a0)
	move.w	#0,inertia(a0)
	bra.s	Knuckles_Boundary_CheckBottom
; ===========================================================================

; ---------------------------------------------------------------------------
; Subroutine allowing Sonic to start rolling when he's moving
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1A9D2:
Knuckles_Roll:
	_btst	#status_secondary.sliding,status_secondary(a0)
	_bne.s	objD0_NoRoll
	move.b	(Ctrl_1_Held_Logical).w,d0
	andi.b	#button_left_mask|button_right_mask,d0		; is left/right being pressed?
	bne.s	objD0_NoRoll	; if yes, branch
	btst	#button_down,(Ctrl_1_Held_Logical).w	; is down being pressed?
	beq.s	objD0_ChkWalk			; if yes, branch
	mvabs.w	inertia(a0),d0

	cmpi.w	#$100,d0		; is Sonic moving at $100 speed or faster?
	bhs.s	objD0_ChkRoll	; if yes, branch
	btst	#status.player.on_object,status(a0)
	bne.s	objD0_NoRoll	; if not, branch
	move.b	#AniIDSonAni_Duck,anim(a0)	;  "duck" animation
; returnKnuckles_1A9F8:
objD0_NoRoll:
	rts
; ---------------------------------------------------------------------------

; objD0_ChkWalk
objD0_ChkWalk:
	cmpi.b	#AniIDSonAni_Duck,anim(a0)	; check if "duck" animation
		bne.s	objD0_NoRoll			;if yes, branch
	move.b	#AniIDSonAni_Walk,anim(a0)	; use "walking" animation
		rts
; ---------------------------------------------------------------------------
; locKnuckles_1A9FA:
objD0_ChkRoll:
	btst	#status.player.rolling,status(a0)	; is Sonic already rolling?
	beq.s	objD0_DoRoll	; if not, branch
	rts

; ---------------------------------------------------------------------------
; locKnuckles_1AA04:
objD0_DoRoll:
	bset	#status.player.rolling,status(a0)
	move.b	#$E,y_radius(a0)
	move.b	#7,x_radius(a0)
	move.b	#AniIDSonAni_Roll,anim(a0)	; use "rolling" animation
	addq.w	#5,y_pos(a0)
	move.w	#SndID_Roll,d0
	jsr	(PlaySound).l	; play rolling sound
	tst.w	inertia(a0)
	bne.s	returnKnuckles_1AA36
	move.w	#$200,inertia(a0)

returnKnuckles_1AA36:
	rts
; End of function Knuckles_Roll


; ---------------------------------------------------------------------------
; Subroutine allowing Knuckles to jump
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1AA38:
Knuckles_Jump:
	move.b	(Ctrl_1_Press_Logical).w,d0
	andi.b	#button_B_mask|button_C_mask|button_A_mask,d0 ; is A, B or C pressed?
	beq.w	returnKnuckles_1AAE6	; if not, return
	moveq	#0,d0
	move.b	angle(a0),d0
	addi.b	#$80,d0
	jsr	CalcRoomOverHead
	cmpi.w	#6,d1			; does Sonic have enough room to jump?
	blt.w	returnKnuckles_1AAE6		; if not, branc
.knux
	move.w	#$600,d2
	btst	#status.player.underwater,status(a0)	; Test if underwater
	beq.s	.notunderwater
	move.w	#$300,d2	; set lower jump speed if underwater

.notunderwater:
	moveq	#0,d0
	move.b	angle(a0),d0
	subi.b	#$40,d0
	jsr	(CalcSine).l
	muls.w	d2,d1
	asr.l	#8,d1
	add.w	d1,x_vel(a0)	; make Sonic jump (in X... this adds nothing on level ground)
	muls.w	d2,d0
	asr.l	#8,d0
	add.w	d0,y_vel(a0)	; make Sonic jump (in Y)
	bset	#status.player.in_air,status(a0)
	bclr	#status.player.pushing,status(a0)
	move.b	#0,double_jump_flag(a0)		;doublejump flag
	addq.l	#4,sp
	move.b	#1,jumping(a0)
	clr.b	stick_to_convex(a0)
	move.w	#SndID_Jump,d0
	jsr	(PlaySound).l	; play jumping sound
	move.b	#$13,y_radius(a0)
	move.b	#9,x_radius(a0)
	btst	#status.player.rolling,status(a0)
	bne.s	Knuckles_RollJump
	move.b	#$E,y_radius(a0)
	move.b	#7,x_radius(a0)
	move.b	#AniIDSonAni_Roll,anim(a0)	; use "jumping" animation
	bset	#status.player.rolling,status(a0)
	addq.w	#5,y_pos(a0)

returnKnuckles_1AAE6:
	rts
; ---------------------------------------------------------------------------
; locKnuckles_1AAE8:
Knuckles_RollJump:
	;bset	#status.player.rolljumping,status(a0)	; don't set the rolling+jumping flag
	rts
; End of function Knuckles_Jump


; ---------------------------------------------------------------------------
; Subroutine letting Knuckles control the height of the jump
; when the jump button is released
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; ===========================================================================
; locKnuckles_1AAF0:
Knuckles_JumpHeight:
	tst.b	jumping(a0)	; is Sonic jumping?
	beq.s	Knuckles_UpVelCap	; if not, branch

	move.w	#-$400,d1
	btst	#status.player.underwater,status(a0)	; is Sonic underwater?
	beq.s	.notunderwater		; if not, branch
	move.w	#-$200,d1
.notunderwater:
	cmp.w	y_vel(a0),d1	; is Sonic going up faster than d1?
	ble.s	.instashield		; if not, branch
	move.b	(Ctrl_1_Held_Logical).w,d0
	andi.b	#button_B_mask|button_C_mask|button_A_mask,d0 ; is a jump button pressed?
	bne.s	.end		; if yes, branch
	move.w	d1,y_vel(a0)	; immediately reduce Sonic's upward speed to d1
.end:
	;no super sonic check here, it was moved to instashield
	rts
.instashield:
	jsr	Sonic_InstaShield
	rts
; ---------------------------------------------------------------------------
; locKnuckles_1AB22:
Knuckles_UpVelCap:
	tst.b	pinball_mode(a0)	; is Sonic charging a spindash or in a rolling-only area?
	bne.s	returnKnuckles_1AB36		; if yes, return
	cmpi.w	#-$FC0,y_vel(a0)	; is Sonic moving up really fast?
	bge.s	returnKnuckles_1AB36		; if not, return
	move.w	#-$FC0,y_vel(a0)	; cap upward speed

returnKnuckles_1AB36:
	rts
; End of subroutine Knuckles_JumpHeight

;super stuff here as sonic
;Sonic_CheckGoSuper
;Sonic_Super
; ---------------------------------------------------------------------------
; Subroutine to check for starting to charge a spindash
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1AC3E:
Knuckles_CheckSpindash:
	tst.b	spindash_flag(a0)
	bne.s	Knuckles_UpdateSpindash
	cmpi.b	#AniIDSonAni_Duck,anim(a0)
	bne.s	returnKnuckles_1AC8C
	move.b	(Ctrl_1_Press_Logical).w,d0
	andi.b	#button_B_mask|button_C_mask|button_A_mask,d0
	beq.w	returnKnuckles_1AC8C
	move.b	#AniIDSonAni_Spindash,anim(a0)
	move.w	#SndID_SpindashRev,d0
	jsr	(PlaySound).l
	addq.l	#4,sp
	move.b	#1,spindash_flag(a0)
	move.w	#0,spindash_counter(a0)
	cmpi.b	#12,air_left(a0)	; if he's drowning, branch to not make dust
	blo.s	+
	move.b	#2,(Sonic_Dust+anim).w
+
	bsr.w	Knuckles_LevelBound
	jsr	AnglePos

returnKnuckles_1AC8C:
	rts
; End of subroutine Knuckles_CheckSpindash


; ---------------------------------------------------------------------------
; Subrouting to update an already-charging spindash
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1AC8E:
Knuckles_UpdateSpindash:
	move.b	(Ctrl_1_Held_Logical).w,d0
	btst	#button_down,d0
	bne.w	Knuckles_ChargingSpindash

	; unleash the charged spindash and start rolling quickly:
	move.b	#$E,y_radius(a0)
	move.b	#7,x_radius(a0)
	move.b	#AniIDSonAni_Roll,anim(a0)
	addq.w	#5,y_pos(a0)	; add the difference between Sonic's rolling and standing heights
	move.b	#0,spindash_flag(a0)
	moveq	#0,d0
	move.b	spindash_counter(a0),d0
	add.w	d0,d0
	move.w	Knuckles_SpindashSpeeds(pc,d0.w),inertia(a0)
	tst.b	(Super_Sonic_flag).w
	beq.s	+
	addi.w	#$300,inertia(a0)
+
	; Determine how long to lag the camera for.
	; Notably, the faster Sonic goes, the less the camera lags.
	; This is seemingly to prevent Sonic from going off-screen.
	move.w	inertia(a0),d0
	subi.w	#$800,d0 ; $800 is the lowest spin dash speed
    if fixBugs
	; To fix a bug in 'ScrollHoriz', we need an extra variable, so this
	; code has been modified to make the delay value only a single byte.
	; The lower byte has been repurposed to hold a copy of the position
	; array index at the time that the spin dash was released.
	; This is used by the fixed 'ScrollHoriz'.
	lsr.w	#7,d0
	neg.w	d0
	addi.w	#$20,d0
	move.b	d0,(Horiz_scroll_delay_val).w
	; Back up the position array index for later.
	move.b	(Sonic_Pos_Record_Index+1).w,(Horiz_scroll_delay_val+1).w
    else
	add.w	d0,d0
	andi.w	#$1F00,d0 ; This line is not necessary, as none of the removed bits are ever set in the first place
	neg.w	d0
	addi.w	#$2000,d0
	move.w	d0,(Horiz_scroll_delay_val).w
    endif

	btst	#status.player.x_flip,status(a0)
	beq.s	+
	neg.w	inertia(a0)
+
	bset	#status.player.rolling,status(a0)
	move.b	#0,(Sonic_Dust+anim).w
	move.w	#SndID_SpindashRelease,d0	; spindash zoom sound
	jsr	(PlaySound).l
	bra.s	objD0_Spindash_ResetScr
; ===========================================================================
; word_1AD0C:
Knuckles_SpindashSpeeds:
	dc.w  $800	; 0
	dc.w  $880	; 1
	dc.w  $900	; 2
	dc.w  $980	; 3
	dc.w  $A00	; 4
	dc.w  $A80	; 5
	dc.w  $B00	; 6
	dc.w  $B80	; 7
	dc.w  $C00	; 8
; ===========================================================================
; locKnuckles_1AD30:
Knuckles_ChargingSpindash:			; If still charging the dash...
	tst.w	spindash_counter(a0)
	beq.s	+
	move.w	spindash_counter(a0),d0
	lsr.w	#5,d0
	sub.w	d0,spindash_counter(a0)
	bcc.s	+
	move.w	#0,spindash_counter(a0)
+
	move.b	(Ctrl_1_Press_Logical).w,d0
	andi.b	#button_B_mask|button_C_mask|button_A_mask,d0
	beq.w	objD0_Spindash_ResetScr
	move.w	#(AniIDSonAni_Spindash<<8)|(AniIDSonAni_Walk<<0),anim(a0)
	move.w	#SndID_SpindashRev,d0
	jsr	(PlaySound).l
	addi.w	#$200,spindash_counter(a0)
	cmpi.w	#$800,spindash_counter(a0)
	blo.s	objD0_Spindash_ResetScr
	move.w	#$800,spindash_counter(a0)

; locKnuckles_1AD78:
objD0_Spindash_ResetScr:
	addq.l	#4,sp
	cmpi.w	#(screen_height/2)-16,(Camera_Y_pos_bias).w
	beq.s	locKnuckles_1AD8C
	bhs.s	+
	addq.w	#4,(Camera_Y_pos_bias).w
+	subq.w	#2,(Camera_Y_pos_bias).w

locKnuckles_1AD8C:
	bsr.w	Knuckles_LevelBound
	jsr	AnglePos
	rts
; End of subroutine Knuckles_UpdateSpindash


; ---------------------------------------------------------------------------
; Subroutine to slow Sonic walking up a slope
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1AD96:
Knuckles_SlopeResist:
	move.b	angle(a0),d0
	addi.b	#$60,d0
	cmpi.b	#$C0,d0
	bhs.s	returnKnuckles_1ADCA
	move.b	angle(a0),d0
	jsr	(CalcSine).l
	muls.w	#$20,d0
	asr.l	#8,d0
	tst.w	inertia(a0)
	beq.s	returnKnuckles_1ADCA
	bmi.s	locKnuckles_1ADC6
	tst.w	d0
	beq.s	+
	add.w	d0,inertia(a0)	; change Sonic's $14
+
	rts
; ---------------------------------------------------------------------------

locKnuckles_1ADC6:
	add.w	d0,inertia(a0)

returnKnuckles_1ADCA:
	rts
; End of subroutine Knuckles_SlopeResist

; ---------------------------------------------------------------------------
; Subroutine to push Sonic down a slope while he's rolling
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1ADCC:
Knuckles_RollRepel:
	move.b	angle(a0),d0
	addi.b	#$60,d0
	cmpi.b	#$C0,d0
	bhs.s	returnKnuckles_1AE06
	move.b	angle(a0),d0
	jsr	(CalcSine).l
	muls.w	#$50,d0
	asr.l	#8,d0
	tst.w	inertia(a0)
	bmi.s	locKnuckles_1ADFC
	tst.w	d0
	bpl.s	locKnuckles_1ADF6
	asr.l	#2,d0

locKnuckles_1ADF6:
	add.w	d0,inertia(a0)
	rts
; ===========================================================================

locKnuckles_1ADFC:
	tst.w	d0
	bmi.s	locKnuckles_1AE02
	asr.l	#2,d0

locKnuckles_1AE02:
	add.w	d0,inertia(a0)

returnKnuckles_1AE06:
	rts
; End of function Knuckles_RollRepel

; ---------------------------------------------------------------------------
; Subroutine to push Sonic down a slope
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1AE08:
Knuckles_SlopeRepel:
	nop
	tst.b	stick_to_convex(a0)
	bne.s	returnKnuckles_1AE42
	tst.w	move_lock(a0)
	bne.s	locKnuckles_1AE44
	move.b	angle(a0),d0
	addi.b	#$20,d0
	andi.b	#$C0,d0
	beq.s	returnKnuckles_1AE42
	mvabs.w	inertia(a0),d0
	cmpi.w	#$280,d0
	bhs.s	returnKnuckles_1AE42
	clr.w	inertia(a0)
	bset	#status.player.in_air,status(a0)
	move.w	#$1E,move_lock(a0)

returnKnuckles_1AE42:
	rts
; ===========================================================================

locKnuckles_1AE44:
	subq.w	#1,move_lock(a0)
	rts
; End of function Knuckles_SlopeRepel

; ---------------------------------------------------------------------------
; Subroutine to return Sonic's angle to 0 as he jumps
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1AE4A:
Knuckles_JumpAngle:
	move.b	angle(a0),d0	; get Sonic's angle
	beq.s	Knuckles_JumpFlip	; if already 0, branch
	bpl.s	locKnuckles_1AE5A	; if higher than 0, branch

	addq.b	#2,d0		; increase angle
	bcc.s	BranchTo_Knuckles_JumpAngleSet
	moveq	#0,d0

BranchTo_Knuckles_JumpAngleSet ; BranchTo
	bra.s	Knuckles_JumpAngleSet
; ===========================================================================

locKnuckles_1AE5A:
	subq.b	#2,d0		; decrease angle
	bcc.s	Knuckles_JumpAngleSet
	moveq	#0,d0

; locKnuckles_1AE60:
Knuckles_JumpAngleSet:
	move.b	d0,angle(a0)
; End of function Knuckles_JumpAngle
	; continue straight to Knuckles_JumpFlip

; ---------------------------------------------------------------------------
; Updates Sonic's secondary angle if he's tumbling
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1AE64:
Knuckles_JumpFlip:
	move.b	flip_angle(a0),d0
	beq.s	returnKnuckles_1AEA8
	tst.w	inertia(a0)
	bmi.s	Knuckles_JumpLeftFlip
; locKnuckles_1AE70:
Knuckles_JumpRightFlip:
	move.b	flip_speed(a0),d1
	add.b	d1,d0
	bcc.s	BranchTo_Knuckles_JumpFlipSet
	subq.b	#1,flips_remaining(a0)
	bcc.s	BranchTo_Knuckles_JumpFlipSet
	move.b	#0,flips_remaining(a0)
	moveq	#0,d0

BranchTo_Knuckles_JumpFlipSet ; BranchTo
	bra.s	Knuckles_JumpFlipSet
; ===========================================================================
; locKnuckles_1AE88:
Knuckles_JumpLeftFlip:
	tst.b	flip_turned(a0)
	bne.s	Knuckles_JumpRightFlip
	move.b	flip_speed(a0),d1
	sub.b	d1,d0
	bcc.s	Knuckles_JumpFlipSet
	subq.b	#1,flips_remaining(a0)
	bcc.s	Knuckles_JumpFlipSet
	move.b	#0,flips_remaining(a0)
	moveq	#0,d0
; locKnuckles_1AEA4:
Knuckles_JumpFlipSet:
	move.b	d0,flip_angle(a0)

returnKnuckles_1AEA8:
	rts
; End of function Knuckles_JumpFlip

; ---------------------------------------------------------------------------
; Subroutine for Sonic to interact with the floor and walls when he's in the air
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1AEAA: Knuckles_Floor:
Knuckles_DoLevelCollision:
	move.l	#Primary_Collision,(Collision_addr).w
	cmpi.b	#$C,top_solid_bit(a0)
	beq.s	+
	move.l	#Secondary_Collision,(Collision_addr).w
+
	move.b	lrb_solid_bit(a0),d5
	move.w	x_vel(a0),d1
	move.w	y_vel(a0),d2
	jsr	(CalcAngle).l
	subi.b	#$20,d0
	andi.b	#$C0,d0
	cmpi.b	#$40,d0
	beq.w	Knuckles_HitLeftWall
	cmpi.b	#$80,d0
	beq.w	Knuckles_HitCeilingAndWalls
	cmpi.b	#$C0,d0
	beq.w	Knuckles_HitRightWall
	jsr	CheckLeftWallDist
	tst.w	d1
	bpl.s	+
	sub.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0) ; stop Sonic since he hit a wall
+
	jsr	CheckRightWallDist
	tst.w	d1
	bpl.s	+
	add.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0) ; stop Sonic since he hit a wall
+
	jsr	Sonic_CheckFloor
	tst.w	d1
	bpl.s	returnKnuckles_1AF8A
	move.b	y_vel(a0),d2
	addq.b	#8,d2
	neg.b	d2
	cmp.b	d2,d1
	bge.s	+
	cmp.b	d2,d0
	blt.s	returnKnuckles_1AF8A
+
	add.w	d1,y_pos(a0)
	move.b	d3,angle(a0)
	bsr.w	Knuckles_ResetOnFloor
	move.b	d3,d0
	addi.b	#$20,d0
	andi.b	#$40,d0
	bne.s	locKnuckles_1AF68
	move.b	d3,d0
	addi.b	#$10,d0
	andi.b	#$20,d0
	beq.s	locKnuckles_1AF5A
	asr	y_vel(a0)
	bra.s	locKnuckles_1AF7C
; ===========================================================================

locKnuckles_1AF5A:
	move.w	#0,y_vel(a0)
	move.w	x_vel(a0),inertia(a0)
	rts
; ===========================================================================

locKnuckles_1AF68:
	move.w	#0,x_vel(a0) ; stop Sonic since he hit a wall
	cmpi.w	#$FC0,y_vel(a0)
	ble.s	locKnuckles_1AF7C
	move.w	#$FC0,y_vel(a0)

locKnuckles_1AF7C:
	move.w	y_vel(a0),inertia(a0)
	tst.b	d3
	bpl.s	returnKnuckles_1AF8A
	neg.w	inertia(a0)

returnKnuckles_1AF8A:
	rts
; ===========================================================================
; locKnuckles_1AF8C:
Knuckles_HitLeftWall:
	jsr	CheckLeftWallDist
	tst.w	d1
	bpl.s	Knuckles_HitCeiling ; branch if distance is positive (not inside wall)
	sub.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0) ; stop Sonic since he hit a wall
	move.w	y_vel(a0),inertia(a0)
	rts
; ===========================================================================
; locKnuckles_1AFA6:
Knuckles_HitCeiling:
	jsr	Sonic_CheckCeiling
	tst.w	d1
	bpl.s	Knuckles_HitFloor ; branch if distance is positive (not inside ceiling)
	sub.w	d1,y_pos(a0)
	tst.w	y_vel(a0)
	bpl.s	returnKnuckles_1AFBE
	move.w	#0,y_vel(a0) ; stop Sonic in y since he hit a ceiling

returnKnuckles_1AFBE:
	rts
; ===========================================================================
; locKnuckles_1AFC0:
Knuckles_HitFloor:
	tst.w	y_vel(a0)
	bmi.s	returnKnuckles_1AFE6
	jsr	Sonic_CheckFloor
	tst.w	d1
	bpl.s	returnKnuckles_1AFE6
	add.w	d1,y_pos(a0)
	move.b	d3,angle(a0)
	bsr.w	Knuckles_ResetOnFloor
	move.w	#0,y_vel(a0)
	move.w	x_vel(a0),inertia(a0)

returnKnuckles_1AFE6:
	rts
; ===========================================================================
; locKnuckles_1AFE8:
Knuckles_HitCeilingAndWalls:
	jsr	CheckLeftWallDist
	tst.w	d1
	bpl.s	+
	sub.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0)	; stop Sonic since he hit a wall
+
	jsr	CheckRightWallDist
	tst.w	d1
	bpl.s	+
	add.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0)	; stop Sonic since he hit a wall
+
	jsr	Sonic_CheckCeiling
	tst.w	d1
	bpl.s	returnKnuckles_1B042
	sub.w	d1,y_pos(a0)
	move.b	d3,d0
	addi.b	#$20,d0
	andi.b	#$40,d0
	bne.s	locKnuckles_1B02C
	move.w	#0,y_vel(a0) ; stop Sonic in y since he hit a ceiling
	rts
; ===========================================================================

locKnuckles_1B02C:
	move.b	d3,angle(a0)
	bsr.w	Knuckles_ResetOnFloor
	move.w	y_vel(a0),inertia(a0)
	tst.b	d3
	bpl.s	returnKnuckles_1B042
	neg.w	inertia(a0)

returnKnuckles_1B042:
	rts
; ===========================================================================
; locKnuckles_1B044:
Knuckles_HitRightWall:
	jsr	CheckRightWallDist
	tst.w	d1
	bpl.s	Knuckles_HitCeiling2
	add.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0) ; stop Sonic since he hit a wall
	move.w	y_vel(a0),inertia(a0)
	rts
; ===========================================================================
; identical to Knuckles_HitCeiling...
; locKnuckles_1B05E:
Knuckles_HitCeiling2:
	jsr	Sonic_CheckCeiling
	tst.w	d1
	bpl.s	Knuckles_HitFloor2
	sub.w	d1,y_pos(a0)
	tst.w	y_vel(a0)
	bpl.s	returnKnuckles_1B076
	move.w	#0,y_vel(a0) ; stop Sonic in y since he hit a ceiling

returnKnuckles_1B076:
	rts
; ===========================================================================
; identical to Knuckles_HitFloor...
; locKnuckles_1B078:
Knuckles_HitFloor2:
	tst.w	y_vel(a0)
	bmi.s	returnKnuckles_1B09E
	jsr	Sonic_CheckFloor
	tst.w	d1
	bpl.s	returnKnuckles_1B09E
	add.w	d1,y_pos(a0)
	move.b	d3,angle(a0)
	bsr.w	Knuckles_ResetOnFloor
	move.w	#0,y_vel(a0)
	move.w	x_vel(a0),inertia(a0)

returnKnuckles_1B09E:
	rts
; End of function Knuckles_DoLevelCollision



; ---------------------------------------------------------------------------
; Subroutine to reset Sonic's mode when he lands on the floor
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1B0A0:
Knuckles_ResetOnFloor:
	tst.b	pinball_mode(a0)
	bne.s	Knuckles_ResetOnFloor_Part3
	move.b	#AniIDSonAni_Walk,anim(a0)
; locKnuckles_1B0AC:
Knuckles_ResetOnFloor_Part2:
	move.b	y_radius(a0),d0
	move.b	#19,y_radius(a0)
	move.b	#9,x_radius(a0)
	btst	#2,status(a0)
	beq.s	Knuckles_ResetOnFloor_Part3
	bclr	#2,status(a0)
	move.b	#AniIDSonAni_Walk,anim(a0)	; use running/walking/standing animation
	subi.b	#19,d0
	ext.w	d0
	add.w	d0,y_pos(a0)
; locKnuckles_1B0DA:
Knuckles_ResetOnFloor_Part3:
	bclr	#status.player.in_air,status(a0)
	bclr	#status.player.pushing,status(a0)
	bclr	#status.player.rolljumping,status(a0)
	move.b	#0,double_jump_flag(a0)
	move.b	#0,jumping(a0)
	move.w	#0,(Chain_Bonus_counter).w
	move.b	#0,flip_angle(a0)
	move.b	#0,flip_turned(a0)
	move.b	#0,flips_remaining(a0)
	move.w	#0,(Sonic_Look_delay_counter).w
	cmpi.b	#AniIDSonAni_Hang2,anim(a0)
	bne.s	returnKnuckles_1B11E
	move.b	#AniIDSonAni_Walk,anim(a0)

returnKnuckles_1B11E:
	rts

; ===========================================================================
; ---------------------------------------------------------------------------
; Sonic when he gets hurt
; ---------------------------------------------------------------------------
; locKnuckles_1B120: Obj_01_Sub_4:
objD0_Hurt:
	tst.w	(Debug_mode_flag).w
	beq.s	objD0_Hurt_Normal
	btst	#button_B,(Ctrl_1_Press).w
	beq.s	objD0_Hurt_Normal
	move.w	#1,(Debug_placement_mode).w
	clr.b	(Control_Locked).w
	rts
; ---------------------------------------------------------------------------
; locKnuckles_1B13A:
objD0_Hurt_Normal:
	tst.b	routine_secondary(a0)
	bmi.w	Knuckles_HurtInstantRecover
	jsr	(ObjectMove).l
	addi.w	#$30,y_vel(a0)
	btst	#status.player.underwater,status(a0)
	beq.s	+
	subi.w	#$20,y_vel(a0)
+
	cmpi.w	#-$100,(Camera_Min_Y_pos).w
	bne.s	+
	andi.w	#$7FF,y_pos(a0)
+
	bsr.w	Knuckles_HurtStop
	bsr.w	Knuckles_LevelBound
	bsr.w	Knuckles_RecordPos
	bsr.w	Knuckles_Animate
	bsr.w	LoadKnucklesDynPLC
	jmp	(DisplaySprite).l
; ===========================================================================
; locKnuckles_1B184:
Knuckles_HurtStop:
    if fixBugs
	; a2 needs to be set here, otherwise KillCharacter
	; will access a dangling pointer!
	movea.l	a0,a2
    endif
	move.w	(Camera_Max_Y_pos).w,d0
    if fixBugs
	; The original code does not consider that the camera boundary
	; may be in the middle of lowering itself, which is why going
	; down the S-tunnel in Green Hill Zone Act 1 fast enough can
	; kill Sonic.
	move.w	(Camera_Max_Y_pos_target).w,d1
	cmp.w	d0,d1
	blo.s	.skip
	move.w	d1,d0
.skip:
    endif
	addi.w	#screen_height,d0
	cmp.w	y_pos(a0),d0
	blt.w	.killcharacter
	bsr.w	Knuckles_DoLevelCollision
	btst	#status.player.in_air,status(a0)
	bne.s	returnKnuckles_1B1C8
	moveq	#0,d0
	move.w	d0,y_vel(a0)
	move.w	d0,x_vel(a0)
	move.w	d0,inertia(a0)
	move.b	d0,obj_control(a0)
	move.b	#AniIDSonAni_Walk,anim(a0)
	subq.b	#2,routine(a0)	; => objD0_Control
	move.w	#$78,invulnerable_time(a0)
	move.b	#0,spindash_flag(a0)
	bra.s	returnKnuckles_1B1C8
.killcharacter:
	jmp	(KillCharacter).l



returnKnuckles_1B1C8:
	rts
; ===========================================================================
; makes Sonic recover control after being hurt before landing
; seems to be unused
; locKnuckles_1B1CA:
Knuckles_HurtInstantRecover:
	subq.b	#2,routine(a0)	; => objD0_Control
	move.b	#0,routine_secondary(a0)
	bsr.w	Knuckles_RecordPos
	bsr.w	Knuckles_Animate
	bsr.w	LoadKnucklesDynPLC
	jmp	(DisplaySprite).l
; ===========================================================================

; ---------------------------------------------------------------------------
; Sonic when he dies
; ...poor Sonic
; ---------------------------------------------------------------------------

; locKnuckles_1B1E6: Obj_01_Sub_6:
objD0_Dead:
	tst.w	(Debug_mode_flag).w
	beq.s	+
	btst	#button_B,(Ctrl_1_Press).w
	beq.s	+
	move.w	#1,(Debug_placement_mode).w
	clr.b	(Control_Locked).w
	rts
+
	bsr.w	CheckGameOverKnuckles
	jsr	(ObjectMoveAndFall).l
	bsr.w	Knuckles_RecordPos
	bsr.w	Knuckles_Animate
	bsr.w	LoadKnucklesDynPLC
	jmp	(DisplaySprite).l

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1B21C:
CheckGameOverKnuckles:
	move.b	#1,(Scroll_lock).w
	move.b	#0,spindash_flag(a0)
	move.w	(Camera_Max_Y_pos).w,d0
	addi.w	#$100,d0
	cmp.w	y_pos(a0),d0
	bge.w	returnKnuckles_1B31A
	move.b	#8,routine(a0)	; => objD0_Gone
	move.w	#60,restart_countdown(a0)
	addq.b	#1,(Update_HUD_lives).w	; update lives counter
	subq.b	#1,(Life_count).w	; subtract 1 from number of lives
	bne.s	objD0_ResetLevel	; if it's not a game over, branch
	move.w	#0,restart_countdown(a0)
	move.b	#ObjID_GameOver,(GameOver_GameText+id).w ; load Obj39 (game over text)
	move.b	#ObjID_GameOver,(GameOver_OverText+id).w ; load Obj39 (game over text)
	move.b	#1,(GameOver_OverText+mapping_frame).w
	move.w	a0,(GameOver_GameText+parent).w
	clr.b	(Time_Over_flag).w
; locKnuckles_1B26E:
objD0_Finished:
	clr.b	(Update_HUD_timer).w
	clr.b	(Update_HUD_timer_2P).w
	move.b	#8,routine(a0)	; => objD0_Gone
	move.w	#MusID_GameOver,d0
	jsr	(PlayMusic).l
	moveq	#PLCID_GameOver,d0
	jmp	(LoadPLC).l
; End of function CheckGameOverKnuckles

; ===========================================================================
; ---------------------------------------------------------------------------
; Sonic when the level is restarted
; ---------------------------------------------------------------------------
; locKnuckles_1B28E:
objD0_ResetLevel:
	tst.b	(Time_Over_flag).w
	beq.s	objD0_ResetLevel_Part2
	move.w	#0,restart_countdown(a0)
	move.b	#ObjID_TimeOver,(TimeOver_TimeText+id).w ; load Obj39
	move.b	#ObjID_TimeOver,(TimeOver_OverText+id).w ; load Obj39
	move.b	#2,(TimeOver_TimeText+mapping_frame).w
	move.b	#3,(TimeOver_OverText+mapping_frame).w
	move.w	a0,(TimeOver_TimeText+parent).w
	bra.s	objD0_Finished
; ---------------------------------------------------------------------------
objD0_ResetLevel_Part2:
	tst.w	(Two_player_mode).w
	beq.s	returnKnuckles_1B31A
	move.b	#0,(Scroll_lock).w
	move.b	#$A,routine(a0)	; => objD0_Respawning
	move.w	(Saved_x_pos).w,x_pos(a0)
	move.w	(Saved_y_pos).w,y_pos(a0)
	move.w	(Saved_art_tile).w,art_tile(a0)
	move.w	(Saved_Solid_bits).w,top_solid_bit(a0)
	clr.w	(Ring_count).w
	clr.b	(Extra_life_flags).w
	move.b	#0,obj_control(a0)
	move.b	#5,anim(a0)
	move.w	#0,x_vel(a0)
	move.w	#0,y_vel(a0)
	move.w	#0,inertia(a0)
	move.b	#1<<status.player.in_air,status(a0)
	move.w	#0,move_lock(a0)
	move.w	#0,restart_countdown(a0)

returnKnuckles_1B31A:
	rts
; ===========================================================================
; ---------------------------------------------------------------------------
; Sonic when he's offscreen and waiting for the level to restart
; ---------------------------------------------------------------------------
; locKnuckles_1B31C: Obj_01_Sub_8:
objD0_Gone:
	tst.w	restart_countdown(a0)
	beq.s	+
	subq.w	#1,restart_countdown(a0)
	bne.s	+
	move.w	#1,(Level_Inactive_flag).w
+
	rts
; ===========================================================================
; ---------------------------------------------------------------------------
; Sonic when he's waiting for the camera to scroll back to where he respawned
; ---------------------------------------------------------------------------
; locKnuckles_1B330: Obj_01_Sub_A:
objD0_Respawning:
	tst.w	(Camera_X_pos_diff).w
	bne.s	+
	tst.w	(Camera_Y_pos_diff).w
	bne.s	+
	move.b	#2,routine(a0)	; => objD0_Control
+
	bsr.w	Knuckles_Animate
	bsr.w	LoadKnucklesDynPLC
	jmp	(DisplaySprite).l
; ===========================================================================


; ---------------------------------------------------------------------------
; Subroutine to animate Knuckles' sprites
; See also: AnimateSprite
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||

; locKnuckles_1B350:
Knuckles_Animate:
	lea	(KnucklesAniData).l,a1
.notsuper:
	moveq	#0,d0
	move.b	anim(a0),d0
	cmp.b	prev_anim(a0),d0	; has animation changed?
	beq.s	KAnim_Do		; if not, branch
	move.b	d0,prev_anim(a0)	; set previous animation
	move.b	#0,anim_frame(a0)	; reset animation frame
	move.b	#0,anim_frame_duration(a0)	; reset frame duration
	bclr	#status.player.pushing,status(a0)
; locKnuckles_1B384:
KAnim_Do:
	add.w	d0,d0
	adda.w	(a1,d0.w),a1	; calculate address of appropriate animation script
	move.b	(a1),d0
	bmi.s	KAnim_WalkRun	; if animation is walk/run/roll/jump, branch
	move.b	status(a0),d1
	andi.b	#1<<status.player.x_flip,d1
	andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),render_flags(a0)
	or.b	d1,render_flags(a0)
	subq.b	#1,anim_frame_duration(a0)	; subtract 1 from frame duration
	bpl.s	KAnim_Delay			; if time remains, branch
	move.b	d0,anim_frame_duration(a0)	; load frame duration
; locKnuckles_1B3AA:
KAnim_Do2:
	moveq	#0,d1
	move.b	anim_frame(a0),d1	; load current frame number
	move.b	1(a1,d1.w),d0		; read sprite number from script
	cmpi.b	#$FC,d0
	bhs.s	KAnim_End_FF		; if animation is complete, branch
; locKnuckles_1B3BA:
KAnim_Next:
	move.b	d0,mapping_frame(a0)	; load sprite number
	addq.b	#1,anim_frame(a0)	; go to next frame
; returnKnuckles_1B3C2:
KAnim_Delay:
	rts
; ===========================================================================
; locKnuckles_1B3C4:
KAnim_End_FF:
	addq.b	#1,d0		; is the end flag = $FF?
	bne.s	KAnim_End_FE	; if not, branch
	move.b	#0,anim_frame(a0)	; restart the animation
	move.b	1(a1),d0	; read sprite number
	bra.s	KAnim_Next
; ===========================================================================
; locKnuckles_1B3D4:
KAnim_End_FE:
	addq.b	#1,d0		; is the end flag = $FE?
	bne.s	KAnim_End_FD	; if not, branch
	move.b	2(a1,d1.w),d0	; read the next byte in the script
	sub.b	d0,anim_frame(a0)	; jump back d0 bytes in the script
	sub.b	d0,d1
	move.b	1(a1,d1.w),d0	; read sprite number
	bra.s	KAnim_Next
; ===========================================================================
; locKnuckles_1B3E8:
KAnim_End_FD:
	addq.b	#1,d0			; is the end flag = $FD?
	bne.s	KAnim_End		; if not, branch
	move.b	2(a1,d1.w),anim(a0)	; read next byte, run that animation
; returnKnuckles_1B3F2:
KAnim_End:
	rts
; ===========================================================================
; locKnuckles_1B3F4:
KAnim_WalkRun:
	addq.b	#1,d0		; is the start flag = $FF?
	bne.w	KAnim_Roll	; if not, branch
	moveq	#0,d0		; is animation walking/running?
	move.b	flip_angle(a0),d0	; if not, branch
	bne.w	KAnim_Tumble
	moveq	#0,d1
	move.b	angle(a0),d0	; get Sonic's angle
	bmi.s	+
	beq.s	+
	subq.b	#1,d0
+
	move.b	status(a0),d2
	andi.b	#1<<status.player.x_flip,d2	; is Sonic mirrored horizontally?
	bne.s	+				; if yes, branch
	not.b	d0				; reverse angle
+
	addi.b	#$10,d0		; add $10 to angle
	bpl.s	+		; if angle is $0-$7F, branch
	moveq	#1<<render_flags.x_flip|1<<render_flags.y_flip,d1
+
	andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),render_flags(a0)
	eor.b	d1,d2
	or.b	d2,render_flags(a0)
	btst	#status.player.pushing,status(a0)
	bne.w	KAnim_Push
	lsr.b	#4,d0		; divide angle by 16
	andi.b	#6,d0		; angle must be 0, 2, 4 or 6
	mvabs.w	inertia(a0),d2	; get Sonic's "speed" for animation purposes
	_btst	#status_secondary.sliding,status_secondary(a0)
	_beq.w	+
	add.w	d2,d2
+
	lea	(KnucklesAni_Run).l,a1	; use running animation
	cmpi.w	#$600,d2		; is Sonic at running speed?
	bhs.s	+			; use running animation
	lea	(KnucklesAni_Walk).l,a1	; if yes, branch
	add.b	d0,d0
+
	add.b	d0,d0
	move.b	d0,d3
	moveq	#0,d1
	move.b	anim_frame(a0),d1
	move.b	1(a1,d1.w),d0
	cmpi.b	#-1,d0
	bne.s	+
	move.b	#0,anim_frame(a0)
	move.b	1(a1),d0
+
	move.b	d0,mapping_frame(a0)
	add.b	d3,mapping_frame(a0)
	subq.b	#1,anim_frame_duration(a0)
	bpl.s	returnKnuckles_1B4ACK
	neg.w	d2
	addi.w	#$800,d2
	bpl.s	+
	moveq	#0,d2
+
	lsr.w	#8,d2
	move.b	d2,anim_frame_duration(a0)	; modify frame duration
	addq.b	#1,anim_frame(a0)		; modify frame number

returnKnuckles_1B4ACK:
	rts
; ===========================================================================
; locKnuckles_1B520:
KAnim_Tumble:
	move.b	flip_angle(a0),d0
	moveq	#0,d1
	move.b	status(a0),d2
	andi.b	#1<<status.player.x_flip,d2
	bne.s	KAnim_Tumble_Left

	andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),render_flags(a0)
	addi.b	#$B,d0
	divu.w	#$16,d0
	addi.b	#$31,d0
	move.b	d0,mapping_frame(a0)
	move.b	#0,anim_frame_duration(a0)
	rts
; ===========================================================================
; locKnuckles_1B54E:
KAnim_Tumble_Left:
	andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),render_flags(a0)
	tst.b	flip_turned(a0)
	beq.s	locKnuckles_1B566K
	ori.b	#1<<render_flags.x_flip,render_flags(a0)
	addi.b	#$B,d0
	bra.s	locKnuckles_1B572K
; ===========================================================================

locKnuckles_1B566K:
	ori.b	#1<<render_flags.x_flip|1<<render_flags.y_flip,render_flags(a0)
	neg.b	d0
	addi.b	#$8F,d0

locKnuckles_1B572K:
	divu.w	#$16,d0
	addi.b	#$31,d0
	move.b	d0,mapping_frame(a0)
	move.b	#0,anim_frame_duration(a0)
	rts
; ===========================================================================
; locKnuckles_1B586:
KAnim_Roll:
	subq.b	#1,anim_frame_duration(a0)	; subtract 1 from frame duration
	bpl.w	KAnim_Delay			; if time remains, branch
	addq.b	#1,d0		; is the start flag = $FE?
	bne.s	KAnim_Push	; if not, branch
	mvabs.w	inertia(a0),d2
	lea	(KnucklesAni_Roll2).l,a1
	cmpi.w	#$600,d2
	bhs.s	+
	lea	(KnucklesAni_Roll).l,a1
+
	neg.w	d2
	addi.w	#$400,d2
	bpl.s	+
	moveq	#0,d2
+
	lsr.w	#8,d2
	move.b	d2,anim_frame_duration(a0)
	move.b	status(a0),d1
	andi.b	#1<<status.player.x_flip,d1
	andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),render_flags(a0)
	or.b	d1,render_flags(a0)
	bra.w	KAnim_Do2
; ===========================================================================

KAnim_Push:
	subq.b	#1,anim_frame_duration(a0)	; subtract 1 from frame duration
	bpl.w	KAnim_Delay			; if time remains, branch
	move.w	inertia(a0),d2
	bmi.s	+
	neg.w	d2
+
	addi.w	#$800,d2
	bpl.s	+
	moveq	#0,d2
+
	lsr.w	#8,d2	;kis2 faster push animation
	move.b	d2,anim_frame_duration(a0)
	lea	(KnucklesAni_Push).l,a1
	move.b	status(a0),d1
	andi.b	#1<<status.player.x_flip,d1
	andi.b	#~(1<<render_flags.x_flip|1<<render_flags.y_flip),render_flags(a0)
	or.b	d1,render_flags(a0)
	bra.w	KAnim_Do2
; ===========================================================================
	even

Knuckles_BeginGlide:
	bclr	#2,status(a0)
	move.b	#10,y_radius(a0)
	move.b	#10,x_radius(a0)
	bclr	#4,status(a0)
	move.b	#1,double_jump_flag(a0)
	addi.w	#$200,y_vel(a0)
	bpl.s	locKnuckles_31659E
	move.w	#0,y_vel(a0)

locKnuckles_31659E:
	moveq	#0,d1
	move.w	#$400,d0
	move.w	d0,inertia(a0)
	btst	#0,status(a0)
	beq.s	locKnuckles_3165B4
	neg.w	d0
	moveq	#-$80,d1

locKnuckles_3165B4:
	move.w	d0,x_vel(a0)
	move.b	d1,double_jump_property(a0)
	move.w	#0,angle(a0)
	move.b	#0,(Gliding_collision_flags).w
	bset	#status.player.in_air,(Gliding_collision_flags).w
	bsr.w	Knuckles_DoGlidingAnimation

returnKnuckles_3165D2:
	rts


objD0_MdAir_Gliding:
	bsr.w	Knuckles_GlideSpeedControl
	jsr	Knuckles_LevelBound
	jsr	(ObjectMove).l
	bsr.w	Knuckles_GlideControl

returnKnuckles_3156B8:
	rts


; =============== S U B	R O U T	I N E =======================================


Knuckles_GlideControl:
	move.b	double_jump_flag(a0),d0
	beq.s	returnKnuckles_3156B8
	cmpi.b	#2,d0
	beq.w	Knuckles_FallingFromGlide
	cmpi.b	#3,d0
	beq.w	Knuckles_Sliding
	cmpi.b	#4,d0
	beq.w	Knuckles_Climbing_Wall
	cmpi.b	#5,d0
	beq.w	Knuckles_Climbing_Onto_Ledge

;Knuckles_NormalGlide:
	; These two lines are not here in S3K.
	move.b	#10,y_radius(a0)
	move.b	#10,x_radius(a0)

	; This function updates 'Gliding_collision_flags'.
	bsr.w	Knuckles_DoLevelCollision2

	btst	#status.player.pushing,(Gliding_collision_flags).w
	bne.w	Knuckles_BeginClimb

	; These two lines are not here in S3K.
	move.b	#19,y_radius(a0)
	move.b	#9,x_radius(a0)

	btst	#status.player.in_air,(Gliding_collision_flags).w
	beq.s	Knuckles_BeginSlide

	move.b	(Ctrl_1_Held_Logical).w,d0
	andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
	bne.s	.continueGliding

	; The player has let go of the jump button, so exit the gliding state
	; and enter the falling state.
	move.b	#2,double_jump_flag(a0)
	move.b	#AniIDKnuxAni_FallAfterGlide,anim(a0)
	bclr	#status.player.x_flip,status(a0)
	tst.w	x_vel(a0)
	bpl.s	+
	bset	#status.player.x_flip,status(a0)
+
	; Divide Knuckles' X velocity by 4.
	asr.w	x_vel(a0)
	asr.w	x_vel(a0)

	move.b	#19,y_radius(a0)
	move.b	#9,x_radius(a0)

	rts
; ---------------------------------------------------------------------------

.continueGliding:
	bra.w	Knuckles_DoGlidingAnimation
; ---------------------------------------------------------------------------

Knuckles_BeginSlide:
	bclr	#status.player.x_flip,status(a0)
	tst.w	x_vel(a0)
	bpl.s	+
	bset	#status.player.x_flip,status(a0)
+
	move.b	angle(a0),d0
	addi.b	#$20,d0
	andi.b	#$C0,d0
	beq.s	locKnuckles_315780

	move.w	inertia(a0),x_vel(a0)
	move.w	#0,y_vel(a0)

	jmp	Knuckles_ResetOnFloor_Part2
; ---------------------------------------------------------------------------

locKnuckles_315780:
	move.b	#3,double_jump_flag(a0)
	move.b	#$CC,mapping_frame(a0)
	move.b	#$7F,anim_frame_duration(a0)
	move.b	#0,anim_frame(a0)

	; The drowning countdown uses the dust clouds' VRAM, so don't create
	; dust if Knuckles is drowning.
	cmpi.b	#12,air_left(a0)
	blo.s	+
	; Create dust clouds.
	move.b	#6,(Sonic_Dust+routine).w
	move.b	#$15,(Sonic_Dust+mapping_frame).w
+
	rts
; ---------------------------------------------------------------------------

Knuckles_BeginClimb:
	tst.b	(Disable_wall_grab).w
	bmi.w	.fail

	move.b	lrb_solid_bit(a0),d5
	move.b	double_jump_property(a0),d0
	addi.b	#$40,d0
	bpl.s	.right

;.left:
	bset	#status.player.x_flip,status(a0)

	jsr	CheckLeftCeilingDist
	or.w	d0,d1
	bne.s	.checkFloorLeft

	addq.w	#1,x_pos(a0)
	bra.s	.success

.right:
	bclr	#status.player.x_flip,status(a0)

	jsr	CheckRightCeilingDist
	or.w	d0,d1
	bne.w	.checkFloorRight
; locKnuckles_3157E8:
.success:
	; These two lines aren't here in S3K.
	move.b	#19,y_radius(a0)
	move.b	#9,x_radius(a0)

	; This sound does not exist in Sonic 2, so the code to play it was
	; removed.
	;moveq	#signextendB(sfx_Grab),d0

	; If Hyper Knuckles glides into a wall at a high-enough
	; speed, then make the screen shake and harm all enemies
	; on-screen.
	; This code is leftover and useless in KiS2.
	tst.b	(Super_Sonic_flag).w
	beq.s	.noQuake

	cmpi.w	#$480,inertia(a0)
	blo.s	.noQuake

	nop
	; This is the code that replaced the above 'nop' in S3K.
	;move.w	#$14,(Glide_screen_shake).w
	;bsr.w	HyperAttackTouchResponse
	;moveq	#signextendB(sfx_Thump),d0

.noQuake:
	;jsr	(PlaySound).l
	move.w	#0,inertia(a0)
	move.w	#0,x_vel(a0)
	move.w	#0,y_vel(a0)
	move.b	#4,double_jump_flag(a0)
	move.b	#$B7,mapping_frame(a0)
	move.b	#$7F,anim_frame_duration(a0)
	move.b	#0,anim_frame(a0)
	move.b	#3,double_jump_property(a0)
	; 'x_sub' holds the X coordinate that Knuckles was at when he first
	; latched onto the wall.
	move.w	x_pos(a0),x_sub(a0)
	rts
; ---------------------------------------------------------------------------

.checkFloorLeft:
	; This adds the Y radius to the X coordinate...
	; This appears to be a bug, but, luckily, the X and Y radius are both
	; 10, so this is harmless.
	move.w	x_pos(a0),d3
	move.b	y_radius(a0),d0
	ext.w	d0
	sub.w	d0,d3
	subq.w	#1,d3
; locKnuckles_31584A:
.checkFloorCommon:
	move.w	y_pos(a0),d2
	subi.w	#11,d2
	jsr	ChkFloorEdge_Part3

	tst.w	d1
	bmi.s	.fail
	cmpi.w	#12,d1
	bhs.s	.fail
	add.w	d1,y_pos(a0)
	bra.w	.success
; ---------------------------------------------------------------------------
; locKnuckles_31586A:
.checkFloorRight:
	; This adds the Y radius to the X coordinate...
	; This appears to be a bug, but, luckily, the X and Y radius are both
	; 10, so this is harmless.
	move.w	x_pos(a0),d3
	move.b	y_radius(a0),d0
	ext.w	d0
	add.w	d0,d3
	addq.w	#1,d3
	bra.s	.checkFloorCommon
; ---------------------------------------------------------------------------
; locKnuckles_31587A:
.fail:
	move.b	#2,double_jump_flag(a0)
	move.b	#AniIDKnuxAni_FallAfterGlide,anim(a0)
	move.b	#19,y_radius(a0)
	move.b	#9,x_radius(a0)
	bset	#status.player.in_air,(Gliding_collision_flags).w
	rts
; ---------------------------------------------------------------------------

Knuckles_FallingFromGlide:
	jsr	Knuckles_ChgJumpDir

	; Apply gravity.
	addi.w	#$38,y_vel(a0)

	; Fall slower when underwater.
	btst	#status.player.underwater,status(a0)
	beq.s	+
	subi.w	#$28,y_vel(a0)
+
	; This function updates 'Gliding_collision_flags'.
	bsr.w	Knuckles_DoLevelCollision2

	btst	#status.player.in_air,(Gliding_collision_flags).w
	bne.s	.return

	; Knuckles has touched the ground.
	move.w	#0,inertia(a0)
	move.w	#0,x_vel(a0)
	move.w	#0,y_vel(a0)

	move.b	y_radius(a0),d0
	subi.b	#19,d0
	ext.w	d0
	add.w	d0,y_pos(a0)

	; This sound does not exist in Sonic 2, so the code to play it was
	; removed.
	;moveq	#signextendB(sfx_GlideLand),d0
	;jsr	(PlaySound).l

	move.b	angle(a0),d0
	addi.b	#$20,d0
	andi.b	#$C0,d0
	beq.s	+
	jmp	Knuckles_ResetOnFloor_Part2
+
	jsr	Knuckles_ResetOnFloor_Part2
	move.w	#$F,move_lock(a0)
	move.b	#AniIDKnuxAni_LandAfterGlide,anim(a0)
; returnKnuckles_315900:
.return:
	rts
; ---------------------------------------------------------------------------

Knuckles_Sliding:
	move.b	(Ctrl_1_Held_Logical).w,d0
	andi.b	#button_A_mask|button_B_mask|button_C_mask,d0
	beq.s	.getUp

	tst.w	x_vel(a0)
	bpl.s	.goingRight

;.goingLeft:
	addi.w	#$20,x_vel(a0)
	bmi.s	.continueSliding2

	bra.s	.getUp
; ---------------------------------------------------------------------------
; locKnuckles_31591C:
.continueSliding2:
	bra.s	.continueSliding
; ---------------------------------------------------------------------------
; locKnuckles_31591E:
.goingRight:
	subi.w	#$20,x_vel(a0)
	bpl.s	.continueSliding
; locKnuckles_315926:
.getUp:
	move.w	#0,inertia(a0)
	move.w	#0,x_vel(a0)
	move.w	#0,y_vel(a0)

	move.b	y_radius(a0),d0
	subi.b	#19,d0
	ext.w	d0
	add.w	d0,y_pos(a0)

	jsr	Knuckles_ResetOnFloor_Part2

	move.w	#$F,move_lock(a0)
	move.b	#AniIDKnuxAni_ClimbLedge,anim(a0)

	rts
; ---------------------------------------------------------------------------
; locKnuckles_315958:
.continueSliding:
	; These two lines aren't here in S3K.
	move.b	#10,y_radius(a0)
	move.b	#10,x_radius(a0)

	bsr.w	Knuckles_DoLevelCollision2

	; Get distance from floor in 'd1', and angle of floor in 'd3'.
	jsr	Sonic_CheckFloor

	; If the distance from the floor is suddenly really high, then
	; Knuckles must have slid off a ledge, so make him enter his falling
	; state.
	cmpi.w	#14,d1
	bge.s	.fall

	add.w	d1,y_pos(a0)
	move.b	d3,angle(a0)

	move.b	#19,y_radius(a0)
	move.b	#9,x_radius(a0)

	; This sound does not exist in Sonic 2, so the code to play it was
	; removed.
	; Play the sliding sound every 8 frames.
;	move.b	(Vint_runcount+3).w,d0
;	andi.b	#7,d0
;	bne.s	+

;	moveq	#signextendB(sfx_GroundSlide),d0
;	jsr	(PlaySound).l
;+
	rts
; ---------------------------------------------------------------------------
; locKnuckles_315988:
.fall:
	move.b	#2,double_jump_flag(a0)
	move.b	#AniIDKnuxAni_FallAfterGlide,anim(a0)

	move.b	#19,y_radius(a0)
	move.b	#9,x_radius(a0)

	bset	#status.player.in_air,(Gliding_collision_flags).w
	rts
; ---------------------------------------------------------------------------

Knuckles_Climbing_Wall:
	tst.b	(Disable_wall_grab).w
	bmi.w	Knuckles_LetGoOfWall

	; If Knuckles' X coordinate is no longer the same as when he first
	; latched onto the wall, then detach him from the wall. This is
	; probably intended to detach Knuckles from the wall if something
	; physically pushes him away from it.
	move.w	x_pos(a0),d0
	cmp.w	x_sub(a0),d0
	bne.w	Knuckles_LetGoOfWall

	; If an object is now carrying Knuckles, then detach him from the
	; wall.
	btst	#status.player.on_object,status(a0)
	bne.w	Knuckles_LetGoOfWall

	move.w	#0,inertia(a0)
	move.w	#0,x_vel(a0)
	move.w	#0,y_vel(a0)

	move.l	#Primary_Collision,(Collision_addr).w
	cmpi.b	#$D,lrb_solid_bit(a0)
	beq.s	+
	move.l	#Secondary_Collision,(Collision_addr).w
+
	move.b	lrb_solid_bit(a0),d5

	; These two lines aren't in S3K.
	move.b	#10,y_radius(a0)
	move.b	#10,x_radius(a0)

	moveq	#0,d1	; Climbing animation delta: make the animation pause.

	btst	#button_up,(Ctrl_1_Held_Logical).w
	beq.w	.notClimbingUp

;.climbingUp:
	; Get Knuckles' distance from the wall in 'd1'.
	move.w	y_pos(a0),d2
	subi.w	#11,d2
	bsr.w	GetDistanceFromWall

	; If the wall is far away from Knuckles, then we must have reached a
	; ledge, so make Knuckles climb up onto it.
	cmpi.w	#4,d1
	bge.w	Knuckles_ClimbUp

	; If Knuckles has encountered a small dip in the wall, then make him
	; stop.
	tst.w	d1
	bne.w	.notMoving

	; Get Knuckles' distance from the ceiling in 'd1'.
	move.b	lrb_solid_bit(a0),d5
	move.w	y_pos(a0),d2
	subq.w	#8,d2
	move.w	x_pos(a0),d3
	jsr	CheckCeilingDist_WithRadius

	; Check if Knuckles has room above him.
	tst.w	d1
	bpl.s	.moveUp

	; Knuckles is bumping into the ceiling, so push him out.
	sub.w	d1,y_pos(a0)

	moveq	#1,d1	; Climbing animation delta: make the animation play forwards.
	bra.w	.finishMoving
; ---------------------------------------------------------------------------
; locKnuckles_315A46:
.moveUp:
	subq.w	#1,y_pos(a0)

	; Super Knuckles and Hyper Knuckles climb walls faster.
	tst.b	(Super_Sonic_flag).w
	beq.s	+
	subq.w	#1,y_pos(a0)
+
	moveq	#1,d1	; Climbing animation delta: make the animation play forwards.

	; Don't let Knuckles climb through the level's upper boundary.
	move.w	(Camera_Min_Y_pos).w,d0

	; If the level wraps vertically, then don't bother with any of this.
	cmpi.w	#-$100,d0
	beq.w	.finishMoving

	; Check if Knuckles is over the level's top boundary.
	addi.w	#16,d0
	cmp.w	y_pos(a0),d0
	ble.w	.finishMoving

	; Knuckles is climbing over the level's top boundary: push him back
	; down.
	move.w	d0,y_pos(a0)
	bra.w	.finishMoving
; ---------------------------------------------------------------------------
; locKnuckles_315A76:
.notClimbingUp:
	btst	#button_down,(Ctrl_1_Held_Logical).w
	beq.w	.finishMoving

;.climbingDown:
	; ...I'm not sure what this code is for.
	cmpi.b	#$BD,mapping_frame(a0)
	bne.s	+
	move.b	#$B7,mapping_frame(a0)
	addq.w	#3,y_pos(a0)
	subq.w	#3,x_pos(a0)
	btst	#status.player.x_flip,status(a0)
	beq.s	+
	addq.w	#3*2,x_pos(a0)
+
	; Get Knuckles' distance from the wall in 'd1'.
	move.w	y_pos(a0),d2
	addi.w	#11,d2
	bsr.w	GetDistanceFromWall

	; If Knuckles is no longer against the wall (he has climbed off the
	; bottom of it) then make him let go.
	tst.w	d1
	bne.w	Knuckles_LetGoOfWall

	; Get Knuckles' distance from the floor in 'd1'.
	move.b	top_solid_bit(a0),d5
	move.w	y_pos(a0),d2
	addi.w	#9,d2
	move.w	x_pos(a0),d3
	jsr	CheckFloorDist_WithRadius

	; Check if Knuckles has room below him.
	tst.w	d1
	bpl.s	.moveDown

	; Knuckles has reached the floor.
	add.w	d1,y_pos(a0)
	move.b	(Primary_Angle).w,angle(a0)

	move.w	#0,inertia(a0)
	move.w	#0,x_vel(a0)
	move.w	#0,y_vel(a0)

	jsr	Knuckles_ResetOnFloor_Part2

	move.b	#AniIDSonAni_Wait,anim(a0)

	rts
; ---------------------------------------------------------------------------
; locKnuckles_315AF4:
.moveDown:
	addq.w	#1,y_pos(a0)

	; Super Knuckles and Hyper Knuckles climb walls faster.
	tst.b	(Super_Sonic_flag).w
	beq.s	+
	addq.w	#1,y_pos(a0)
+
	moveq	#-1,d1	; Climbing animation delta: make the animation play backwards.

; locKnuckles_315B04:
.finishMoving:
	; This block of code is in S3K, but not KiS2:
    if 0
	; This code detaches Knuckles from the wall if there is ground
	; directly below him. Note that this code specifically does not run
	; if the player is holding up or down: this is because similar code
	; already runs if either of those buttons are being held. Presumably,
	; this check was added so that Knuckles would properly detach from
	; the wall if a rising floor (think Marble Garden Zone Act 2) came up
	; from under him. With that said, KiS2 lacks this logic, and yet
	; Knuckles seems to detach from the wall in Hill Top Zone's rising
	; wall section just fine, so I'm not sure whether this code was ever
	; actually needed in the first place.
	move.b	(Ctrl_1_Held_Logical).w,d0
	andi.b	#button_up_mask|button_down_mask,d0
	bne.s	.isMovingUpOrDown

	; Get Knuckles' distance from the floor in 'd1'.
	move.b	top_solid_bit(a0),d5
	move.w	y_pos(a0),d2
	addi.w	#9,d2
	move.w	x_pos(a0),d3
	jsr	CheckFloorDist_WithRadius

	; Check if Knuckles has room below him.
	tst.w	d1
	bmi.w	.reachedFloor

	; Bug! 'd1' has been overwritten by 'CheckFloorDist_WithRadius', but
	; the code after this needs it for updating Knuckles' animation. This
	; bug is the reason why Knuckles resets to his first climbing frame
	; when the player is not holding up or down.
    endif

.isMovingUpOrDown:
	; If Knuckles has not moved, skip this.
	tst.w	d1
	beq.s	.notMoving

	; Only animate every 4 frames.
	subq.b	#1,double_jump_property(a0)
	bpl.s	.notMoving
	move.b	#3,double_jump_property(a0)

	; Add delta to animation frame.
	add.b	mapping_frame(a0),d1

	; Make the animation loop.
	cmpi.b	#$B7,d1
	bhs.s	+
	move.b	#$BC,d1
+
	cmpi.b	#$BC,d1
	bls.s	+
	move.b	#$B7,d1
+
	; Apply the frame.
	move.b	d1,mapping_frame(a0)
; locKnuckles_315B30:
.notMoving:
	move.b	#$20,anim_frame_duration(a0)
	move.b	#0,anim_frame(a0)

	; These two lines aren't in S3K.
	move.b	#19,y_radius(a0)
	move.b	#9,x_radius(a0)

	move.w	(Ctrl_1_Held_Logical).w,d0
	andi.w	#button_A_mask|button_B_mask|button_C_mask,d0
	beq.s	.hasNotJumped

	; Knuckles has jumped off the wall.
	move.w	#-$380,y_vel(a0)
	move.w	#$400,x_vel(a0)

	bchg	#status.player.x_flip,status(a0)
	bne.s	+
	neg.w	x_vel(a0)
+
	bset	#status.player.in_air,status(a0)
	move.b	#1,jumping(a0)

	move.b	#14,y_radius(a0)
	move.b	#7,x_radius(a0)

	move.b	#AniIDSonAni_Roll,anim(a0)
	bset	#status.player.rolling,status(a0)
	move.b	#0,double_jump_flag(a0)
; returnKnuckles_315B94:
.hasNotJumped:
	rts
; ---------------------------------------------------------------------------

Knuckles_ClimbUp:
	move.b	#5,double_jump_flag(a0)		  ; Climb up to	the floor above	you

	cmpi.b	#$BD,mapping_frame(a0)
	beq.s	+

	move.b	#0,double_jump_property(a0)
	bsr.s	Knuckles_DoLedgeClimbingAnimation
+
	rts
; ---------------------------------------------------------------------------
; locKnuckles_315BAE:
Knuckles_LetGoOfWall:
	move.b	#2,double_jump_flag(a0)

	move.w	#(AniIDKnuxAni_FallAfterGlide<<8)|AniIDKnuxAni_FallAfterGlide,anim(a0)
	move.b	#$CB,mapping_frame(a0)
	move.b	#7,anim_frame_duration(a0)
	move.b	#1,anim_frame(a0)

	move.b	#19,y_radius(a0)
	move.b	#9,x_radius(a0)

	rts
; End of function Knuckles_GlideControl


; =============== S U B	R O U T	I N E =======================================

; sub_315BDA:
Knuckles_DoLedgeClimbingAnimation:
	moveq	#0,d0
	move.b	double_jump_property(a0),d0
	lea	.frames(pc,d0.w),a1

	move.b	(a1)+,mapping_frame(a0)

	move.b	(a1)+,d0
	ext.w	d0
	btst	#status.player.x_flip,status(a0)
	beq.s	+
	neg.w	d0
+
	add.w	d0,x_pos(a0)

	move.b	(a1)+,d1
	ext.w	d1
	add.w	d1,y_pos(a0)

	move.b	(a1)+,anim_frame_duration(a0)

	addq.b	#4,double_jump_property(a0)
	move.b	#0,anim_frame(a0)
	rts
; End of function Knuckles_DoLedgeClimbingAnimation

; ---------------------------------------------------------------------------
; Strangely, the last frame uses frame $D2. It will never be seen, however,
; because it is immediately overwritten by Knuckles' waiting animation.

; word_315C12:
.frames:
	; mapping_frame, x_pos, y_pos, anim_frame_timer
	dc.b $BD,   3,  -3,   6
	dc.b $BE,   8, -10,   6
	dc.b $BF,  -8, -12,   6
	dc.b $D2,   8,  -5,   6
.framesEnd:

; =============== S U B	R O U T	I N E =======================================

; sub_315C22:
GetDistanceFromWall:
	move.b	lrb_solid_bit(a0),d5
	btst	#status.player.x_flip,status(a0)
	bne.s	.facingLeft

;.facingRight:
	move.w	x_pos(a0),d3
	jmp	CheckRightWallDist_WithRadius
; ---------------------------------------------------------------------------
; locKnuckles_315C36:
.facingLeft:
	move.w	x_pos(a0),d3
	subq.w	#1,d3
	jmp	CheckLeftWallDist_WithRadius
; End of function GetDistanceFromWall

; ---------------------------------------------------------------------------
; START	OF FUNCTION CHUNK FOR Knuckles_GlideControl
; Knuckles_Climbing_Up:
Knuckles_Climbing_Onto_Ledge:
	tst.b	anim_frame_duration(a0)
	bne.s	returnKnuckles_315C7A

	bsr.w	Knuckles_DoLedgeClimbingAnimation

	; Have we reached the end of the ledge-climbing animation?
	cmpi.b	#Knuckles_DoLedgeClimbingAnimation.framesEnd-Knuckles_DoLedgeClimbingAnimation.frames,double_jump_property(a0)
	bne.s	returnKnuckles_315C7A

	; Yes.
	move.w	#0,inertia(a0)
	move.w	#0,x_vel(a0)
	move.w	#0,y_vel(a0)

	btst	#status.player.x_flip,status(a0)
	beq.s	+
	subq.w	#1,x_pos(a0)
+
	jsr	Knuckles_ResetOnFloor_Part2
	move.b	#AniIDSonAni_Wait,anim(a0)

returnKnuckles_315C7A:
	rts
; END OF FUNCTION CHUNK	FOR Knuckles_GlideControl

; =============== S U B	R O U T	I N E =======================================

; sub_315C7C:
Knuckles_DoGlidingAnimation:
	move.b	#$20,anim_frame_duration(a0)
	move.b	#0,anim_frame(a0)
	move.w	#(AniIDKnuxAni_Glide<<8)|AniIDKnuxAni_Glide,anim(a0)
	bclr	#status.player.pushing,status(a0)
	bclr	#status.player.x_flip,status(a0)

	; Update Knuckles' frame, depending on where he's facing.
	moveq	#0,d0
	move.b	double_jump_property(a0),d0
	addi.b	#$10,d0
	lsr.w	#5,d0
	move.b	.frames(pc,d0.w),d1
	move.b	d1,mapping_frame(a0)
	cmpi.b	#$C4,d1
	bne.s	+
	bset	#status.player.x_flip,status(a0)
	move.b	#$C0,mapping_frame(a0)
+
	rts
; End of function Knuckles_DoGlidingAnimation

; ---------------------------------------------------------------------------
; byte_315CC2:
.frames:	dc.b $C0, $C1, $C2, $C3, $C4, $C3, $C2, $C1

; =============== S U B	R O U T	I N E =======================================


Knuckles_GlideSpeedControl:
	cmpi.b	#1,double_jump_flag(a0)
	bne.w	.doNotKillspeed

	move.w	inertia(a0),d0
	cmpi.w	#$400,d0
	bhs.s	.mediumSpeed

;.lowSpeed:
	; Increase Knuckles' speed.
	addq.w	#8,d0
	bra.s	.applySpeed
; ---------------------------------------------------------------------------
; locKnuckles_315CE2:
.mediumSpeed:
	; If Knuckles is at his speed limit, then don't increase his speed.
	cmpi.w	#$1800,d0
	bhs.s	.applySpeed

	; If Knuckles is turning, then don't increase his speed either.
	move.b	double_jump_property(a0),d1
	andi.b	#$7F,d1
	bne.s	.applySpeed

	; Increase Knuckles' speed.
	addq.w	#4,d0

	; Super Knuckles and Hyper Knuckles glide faster.
	tst.b	(Super_Sonic_flag).w
	beq.s	.applySpeed
	addq.w	#8,d0
; locKnuckles_315CFC:
.applySpeed:
	move.w	d0,inertia(a0)

	move.b	double_jump_property(a0),d0
	btst	#button_left,(Ctrl_1_Held_Logical).w
	beq.s	.notHoldingLeft

;.holdingLeft:
	; Playing is holding left.
	cmpi.b	#$80,d0
	beq.s	.notHoldingLeft
	tst.b	d0
	bpl.s	+
	neg.b	d0
+
	addq.b	#2,d0
	bra.s	.setNewTurningValue
; ---------------------------------------------------------------------------
; locKnuckles_315D1C:
.notHoldingLeft:
	btst	#button_right,(Ctrl_1_Held_Logical).w
	beq.s	.notHoldingRight

;.holdingRight:
	; Playing is holding right.
	tst.b	d0
	beq.s	.notHoldingRight
	bmi.s	+
	neg.b	d0
+
	addq.b	#2,d0
	bra.s	.setNewTurningValue
; ---------------------------------------------------------------------------
; locKnuckles_315D30:
.notHoldingRight:
	move.b	d0,d1
	andi.b	#$7F,d1
	beq.s	.setNewTurningValue
	addq.b	#2,d0
; locKnuckles_315D3A:
.setNewTurningValue:
	move.b	d0,double_jump_property(a0)

	move.b	double_jump_property(a0),d0
	jsr	CalcSine
	muls.w	inertia(a0),d1
	asr.l	#8,d1
	move.w	d1,x_vel(a0)

	; Is Knuckles is falling at a high speed, then create a parachute
	; effect, where gliding makes Knuckles fall slower.
	cmpi.w	#$80,y_vel(a0)
	blt.s	.fallingSlow
	subi.w	#$20,y_vel(a0)
	bra.s	.fallingFast
; ---------------------------------------------------------------------------
; locKnuckles_315D62:
.fallingSlow:
	; Apply gravity.
	addi.w	#$20,y_vel(a0)
; locKnuckles_315D68:
.fallingFast:
	; If Knuckles is above the level's top boundary, then kill his
	; horizontal speed.
	move.w	(Camera_Min_Y_pos).w,d0
	cmpi.w	#-$100,d0
	beq.w	.doNotKillspeed

	addi.w	#$10,d0
	cmp.w	y_pos(a0),d0
	ble.w	.doNotKillspeed

	asr.w	x_vel(a0)
	asr.w	inertia(a0)
; locKnuckles_315D88:
.doNotKillspeed:
	cmpi.w	#$60,(Camera_Y_pos_bias).w
	beq.s	.doNotModifyBias
	bhs.s	+
	addq.w	#2*2,(Camera_Y_pos_bias).w
+
	subq.w	#2,(Camera_Y_pos_bias).w
; returnKnuckles_315D9A:
.doNotModifyBias:
	rts
; End of function Knuckles_GlideSpeedControl


Knuckles_DoLevelCollision2:
	move.l	#Primary_Collision,(Collision_addr).w
	cmpi.b	#$C,top_solid_bit(a0)
	beq.s	+
	move.l	#Secondary_Collision,(Collision_addr).w
+
	move.b	lrb_solid_bit(a0),d5
	move.w	x_vel(a0),d1
	move.w	y_vel(a0),d2
	jsr	(CalcAngle).l
	subi.b	#$20,d0
	andi.b	#$C0,d0
	cmpi.b	#$40,d0
	beq.w	Knuckles_HitLeftWall_2
	cmpi.b	#$80,d0
	beq.w	Knuckles_HitCeilingAndWalls_2
	cmpi.b	#$C0,d0
	beq.w	Knuckles_HitRightWall_2
	jsr	CheckLeftWallDist
	tst.w	d1
	bpl.s	+
	sub.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0) ; stop Knuckles since he hit a wall
	bset	#status.player.pushing,(Gliding_collision_flags).w
+
	jsr	CheckRightWallDist
	tst.w	d1
	bpl.s	+
	add.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0) ; stop Knuckles since he hit a wall
	bset	#status.player.pushing,(Gliding_collision_flags).w
+
	jsr	Sonic_CheckFloor
	tst.w	d1
	bpl.s	returnKnuckles_1AF8A_2
	add.w	d1,y_pos(a0)
	move.b	d3,angle(a0)
	move.w	#0,y_vel(a0)
	bclr	#status.player.in_air,(Gliding_collision_flags).w

returnKnuckles_1AF8A_2:
	rts
; ===========================================================================
; locKnuckles_1AF8C:
Knuckles_HitLeftWall_2:
	jsr	CheckLeftWallDist
	tst.w	d1
	bpl.s	Knuckles_HitCeiling_2 ; branch if distance is positive (not inside wall)
	sub.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0) ; stop Sonic since he hit a wall
	bset	#status.player.pushing,(Gliding_collision_flags).w

; locKnuckles_1AFA6:
Knuckles_HitCeiling_2:
	jsr	Sonic_CheckCeiling
	tst.w	d1
	bpl.s	Knuckles_HitFloor_2 ; branch if distance is positive (not inside ceiling)
	neg.w	d1
	cmpi.w	#20,d1
	bhs.s	locKnuckles_316A08
	add.w	d1,y_pos(a0)
	tst.w	y_vel(a0)
	bpl.s	returnKnuckles_1AFBE_2
	move.w	#0,y_vel(a0) ; stop Knuckles in y since he hit a ceiling

returnKnuckles_1AFBE_2:
	rts

locKnuckles_316A08:
	jsr	CheckRightWallDist
	tst.w	d1
	bpl.s	returnKnuckles_316A20
	add.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0)
	bset	#status.player.pushing,(Gliding_collision_flags).w

returnKnuckles_316A20:
	rts
; ===========================================================================
; locKnuckles_1AFC0:
Knuckles_HitFloor_2:
	tst.w	y_vel(a0)
	bmi.s	returnKnuckles_1AFE6_2
	jsr	Sonic_CheckFloor
	tst.w	d1
	bpl.s	returnKnuckles_1AFE6_2
	add.w	d1,y_pos(a0)
	move.b	d3,angle(a0)
	move.w	#0,y_vel(a0)
	bclr	#status.player.in_air,(Gliding_collision_flags).w

returnKnuckles_1AFE6_2:
	rts
; ===========================================================================
; locKnuckles_1AFE8:
Knuckles_HitCeilingAndWalls_2:
	jsr	CheckLeftWallDist
	tst.w	d1
	bpl.s	+
	sub.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0)	; stop Knuckles since he hit a wall
	bset	#status.player.pushing,(Gliding_collision_flags).w
+
	jsr	CheckRightWallDist
	tst.w	d1
	bpl.s	+
	add.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0)	; stop Knuckles since he hit a wall
	bset	#status.player.pushing,(Gliding_collision_flags).w
+
	jsr	Sonic_CheckCeiling
	tst.w	d1
	bpl.s	returnKnuckles_1B042_2
	sub.w	d1,y_pos(a0)
	move.w	#0,y_vel(a0) ; stop Knuckles in y since he hit a ceiling

returnKnuckles_1B042_2:
	rts
; ===========================================================================
; locKnuckles_1B044:
Knuckles_HitRightWall_2:
	jsr	CheckRightWallDist
	tst.w	d1
	bpl.s	Knuckles_HitCeiling2_2
	add.w	d1,x_pos(a0)
	move.w	#0,x_vel(a0) ; stop Knuckles since he hit a wall
	bset	#status.player.pushing,(Gliding_collision_flags).w

; identical to Knuckles_HitCeiling...
; locKnuckles_1B05E:
Knuckles_HitCeiling2_2:
	jsr	Sonic_CheckCeiling
	tst.w	d1
	bpl.s	Knuckles_HitFloor2_2
	sub.w	d1,y_pos(a0)
	tst.w	y_vel(a0)
	bpl.s	returnKnuckles_1B076_2
	move.w	#0,y_vel(a0) ; stop Knuckles in y since he hit a ceiling

returnKnuckles_1B076_2:
	rts
; ===========================================================================
; identical to Knuckles_HitFloor...
; locKnuckles_1B078:
Knuckles_HitFloor2_2:
	tst.w	y_vel(a0)
	bmi.s	returnKnuckles_1B09E_2
	jsr	Sonic_CheckFloor
	tst.w	d1
	bpl.s	returnKnuckles_1B09E_2
	add.w	d1,y_pos(a0)
	move.b	d3,angle(a0)
	move.w	#0,y_vel(a0)
	bclr	#status.player.in_air,(Gliding_collision_flags).w

returnKnuckles_1B09E_2:
	rts
; End of function Knuckles_DoLevelCollision2
	even


;Animation data for Knuckles

KnucklesAniData:		offsetTable
				offsetTableEntry.w KnucklesAni_Walk		;  0 ;   0
				offsetTableEntry.w KnucklesAni_Run		;  1 ;   1
				offsetTableEntry.w KnucklesAni_Roll		;  2 ;   2
				offsetTableEntry.w KnucklesAni_Roll2		;  3 ;   3
				offsetTableEntry.w KnucklesAni_Push		;  4 ;   4
				offsetTableEntry.w KnucklesAni_Wait		;  5 ;   5
				offsetTableEntry.w KnucklesAni_Balance		;  6 ;   6
				offsetTableEntry.w KnucklesAni_LookUp		;  7 ;   7
				offsetTableEntry.w KnucklesAni_Duck		;  8 ;   8
				offsetTableEntry.w KnucklesAni_Spindash		;  9 ;   9
				offsetTableEntry.w KnucklesAni_Unused		; 10 ;  $A
				offsetTableEntry.w KnucklesAni_Pull		; 11 ;  $B
				offsetTableEntry.w KnucklesAni_Balance2		; 12 ;  $C
				offsetTableEntry.w KnucklesAni_Stop		; 13 ;  $D
				offsetTableEntry.w KnucklesAni_Float		; 14 ;  $E
				offsetTableEntry.w KnucklesAni_Float2		; 15 ;  $F
				offsetTableEntry.w KnucklesAni_Spring		; 16 ; $10
				offsetTableEntry.w KnucklesAni_Hang		; 17 ; $11
				offsetTableEntry.w KnucklesAni_Unused_0		; 18 ; $12
				offsetTableEntry.w KnucklesAni_S3EndingPose	; 19 ; $13
				offsetTableEntry.w KnucklesAni_WFZHang		; 20 ; $14
				offsetTableEntry.w KnucklesAni_Bubble		; 21 ; $15
				offsetTableEntry.w KnucklesAni_DeathBW		; 22 ; $16
				offsetTableEntry.w KnucklesAni_Drown		; 23 ; $17
				offsetTableEntry.w KnucklesAni_Death		; 24 ; $18
				offsetTableEntry.w KnucklesAni_OilSlide		; 25 ; $19
				offsetTableEntry.w KnucklesAni_Hurt		; 26 ; $1A
				offsetTableEntry.w KnucklesAni_OilSlide_0	; 27 ; $1B
				offsetTableEntry.w KnucklesAni_Blank		; 28 ; $1C
				offsetTableEntry.w KnucklesAni_Unused_1		; 29 ; $1D
				offsetTableEntry.w KnucklesAni_Unused_2		; 30 ; $1E
				offsetTableEntry.w KnucklesAni_Transform	; 31 ; $1F
				offsetTableEntry.w KnucklesAni_Lying		; 32 ; $20
				offsetTableEntry.w KnucklesAni_LieDown		; 33 ; $21
				offsetTableEntry.w KnucklesAni_Spindash		; 34 ; $22	;InstaShield
				offsetTableEntry.w KnucklesAni_Blank		; 35 ; $23	;HaulAss
				offsetTableEntry.w KnucklesAni_Blank		; 36 ; $24	;Fly
				offsetTableEntry.w KnucklesAni_Blank		; 37 ; $25	;Carry
				offsetTableEntry.w KnucklesAni_Blank		; 38 ; $26	;CarryUp
				offsetTableEntry.w KnucklesAni_Blank		; 39 ; $27	;Tired
				offsetTableEntry.w KnucklesAni_Blank		; 40 ; $28	;CarryTired
				offsetTableEntry.w KnucklesAni_Blank		; 41 ; $29	;Swim
				offsetTableEntry.w KnucklesAni_Blank		; 42 ; $2A	;SwimUp
				offsetTableEntry.w KnucklesAni_Blank		; 43 ; $2B	;SwimCarry
				offsetTableEntry.w KnucklesAni_Blank		; 42 ; $2A	;SwimTired
KnuxAni_Glide_ptr:		offsetTableEntry.w KnucklesAni_Gliding		; 44 ; $2C
KnuxAni_FallAfterGlide_ptr:	offsetTableEntry.w KnucklesAni_FallFromGlide	; 45 ; $2D
KnuxAni_ClimbLedge_ptr:		offsetTableEntry.w KnucklesAni_GetUp		; 46 ; $2E
KnuxAni_LandAfterGlide_ptr:	offsetTableEntry.w KnucklesAni_HardFall		; 47 ; $2F
KnuxAni_ShadowBox_ptr:		offsetTableEntry.w KnucklesAni_Badass		; 48 ; $30
				offsetTableEntry.w KnucklesAni_HangFromTails		; 49 ; $2A

KnucklesAni_Walk:	dc.b $FF,  7,  8,  1,  2,  3,  4,  5,  6,$FF
	rev02even

KnucklesAni_Run:	dc.b $FF,$21,$22,$23,$24,$FF,$FF,$FF,$FF,$FF
	rev02even

KnucklesAni_Roll:	dc.b $FE,$9A,$96,$9A,$97,$9A,$98,$9A,$99,$FF
	rev02even

KnucklesAni_Roll2:	dc.b $FE,$9A,$96,$9A,$97,$9A,$98,$9A,$99,$FF
	rev02even

KnucklesAni_Push:	dc.b $FD,$CE,$CF,$D0,$D1,$FF,$FF,$FF,$FF,$FF
	rev02even
KnucklesAni_Wait:
	dc.b   5,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56
	dc.b $56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56
	dc.b $56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56
	dc.b $56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$56,$D2
	dc.b $D2,$D2,$D3,$D3,$D3,$D2,$D2,$D2,$D3,$D3,$D3,$D2,$D2
	dc.b $D2,$D3,$D3,$D3,$D2,$D2,$D2,$D3,$D3,$D3,$D2,$D2,$D2
	dc.b $D3,$D3,$D3,$D2,$D2,$D2,$D3,$D3,$D3,$D2,$D2,$D2,$D3
	dc.b $D3,$D3,$D2,$D2,$D2,$D3,$D3,$D3,$D2,$D2,$D2,$D3,$D3
	dc.b $D3,$D4,$D4,$D4,$D4,$D4,$D7,$D8,$D9,$DA,$DB,$D8,$D9
	dc.b $DA,$DB,$D8,$D9,$DA,$DB,$D8,$D9,$DA,$DB,$D8,$D9,$DA
	dc.b $DB,$D8,$D9,$DA,$DB,$D8,$D9,$DA,$DB,$D8,$D9,$DA,$DB
	dc.b $DC,$DD,$DC,$DD,$DE,$DE,$D8,$D7,$FF
	rev02even
KnucklesAni_Balance:
	dc.b   3,$9F,$9F,$A0,$A0,$A1,$A1,$A2,$A2,$A3,$A3,$A4,$A4
	dc.b $A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5
	dc.b $A5,$A5,$A6,$A6,$A6,$A7,$A7,$A7,$A8,$A8,$A9,$A9,$AA
	dc.b $AA,$FE,  6
	rev02even
KnucklesAni_LookUp:	dc.b   5,$D5,$D6,$FE,  1
	rev02even
KnucklesAni_Duck:	dc.b   5,$9B,$9C,$FE,  1
	rev02even
KnucklesAni_Spindash:	dc.b   0,$86,$87,$86,$88,$86,$89,$86,$8A,$86,$8B,$FF
	rev02even
KnucklesAni_Unused:
	dc.b   9,$BA,$C5,$C6,$C6,$C6,$C6,$C6,$C6,$C7,$C7,$C7,$C7
	dc.b $C7,$C7,$C7,$C7,$C7,$C7,$C7,$C7,$FD,  0
	rev02even
KnucklesAni_Pull:	dc.b  $F,$8F,$FF
	rev02even
KnucklesAni_Balance2:
	dc.b   3,$A1,$A1,$A2,$A2,$A3,$A3,$A4,$A4,$A5,$A5,$A5,$A5
	dc.b $A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5,$A5,$A6,$A6
	dc.b $A6,$A7,$A7,$A7,$A8,$A8,$A9,$A9,$AA,$AA,$FE
	dc.b   6
	rev02even
KnucklesAni_Stop:	dc.b   3,$9D,$9E,$9F,$A0,$FD,	0
	rev02even
KnucklesAni_Float:	dc.b   7,$C0,$FF
	rev02even
KnucklesAni_Float2:	dc.b   5,$C0,$C1,$C2,$C3,$C4,$C5,$C6,$C7,$C8,$C9,$FF
	rev02even
KnucklesAni_Spring:	dc.b $2F,$8E,$FD,  0
	rev02even
KnucklesAni_Hang:	dc.b   1,$AE,$AF,$FF
	rev02even
KnucklesAni_Unused_0:	dc.b  $F,$43,$43,$43,$FE,  1
	rev02even
KnucklesAni_S3EndingPose:
	dc.b   5,$B1,$B2,$B2,$B2,$B3,$B4,$FE,  1,  7,$B1,$B3,$B3
	dc.b $B3,$B3,$B3,$B3,$B2,$B3,$B4,$B3,$FE,  4
	rev02even
KnucklesAni_WFZHang:	dc.b $13,$91,$FF
	rev02even
KnucklesAni_Bubble:	dc.b  $B,$B0,$B0,  3,  4,$FD,  0
	rev02even
KnucklesAni_DeathBW:	dc.b $20,$AC,$FF
	rev02even
KnucklesAni_Drown:	dc.b $20,$AD,$FF
	rev02even
KnucklesAni_Death:	dc.b $20,$AB,$FF
	rev02even
KnucklesAni_OilSlide:	dc.b   9,$8C,$FF
	rev02even
KnucklesAni_Hurt:	dc.b $40,$8D,$FF
	rev02even
KnucklesAni_OilSlide_0:	dc.b   9,$8C,$FF
	rev02even
KnucklesAni_Blank:	dc.b $77,  0,$FF
	rev02even
KnucklesAni_Unused_1:	dc.b $13,$D0,$D1,$FF
	rev02even
KnucklesAni_Unused_2:	dc.b   3,$CF,$C8,$C9,$CA,$CB,$FE,  4
	rev02even
KnucklesAni_Lying:	dc.b $13,$D2,$D3,$FF
	rev02even
KnucklesAni_LieDown:	dc.b  $F,$9C,$FD,  0
	rev02even
KnucklesAni_Gliding:	dc.b $1F,$C0,$FF
	rev02even
KnucklesAni_FallFromGlide:	dc.b   7,$CA,$CB,$FE,	 1
	rev02even
KnucklesAni_GetUp:	dc.b  $F,$CD,$FD,  0
	rev02even
KnucklesAni_HardFall:	dc.b  $F,$9C,$FD,  0
	rev02even
KnucklesAni_Badass:
	dc.b   5,$D8,$D9,$DA,$DB,$D8,$D9,$DA,$DB,$D8,$D9,$DA,$DB
	dc.b $D8,$D9,$DA,$DB,$D8,$D9,$DA,$DB,$D8,$D9,$DA,$DB,$D8
	dc.b $D9,$DA,$DB,$D8,$D9,$DA,$DB,$DC,$DD,$DC,$DD,$DE,$DE
	dc.b $FF
	rev02even
KnucklesAni_Transform:
	dc.b   2,$EB,$EB,$EC,$ED,$EC,$ED,$EC,$ED,$EC,$ED,$EC,$ED
	dc.b $FD,  0
	even
KnucklesAni_HangFromTails:
	dc.b	$13, $91, $90, $90, $90, $90, $90, $90, $92, $92, $92, $92, $92, $92, $91, $91, $FF
	even

; ===========================================================================
LoadKnucklesDynPLC:
	move.b	mapping_frame(a0),d0		; get Knuckles' current frame
; loc_1B84E:
LoadKnucklesDynPLC_Part2:
	cmp.b	(Sonic_LastLoadedDPLC).w,d0	; has the frame changed?
	beq.s	.end			; if not, nothing to do
	move.b	d0,(Sonic_LastLoadedDPLC).w	; update cached frame number
	lea	(MapRUnc_Knuckles).l,a2		; load Sonic DPLC table
	move.l	#ArtUnc_Knuckles,d6		; base Sonic art pointer
.sonic:
	move.w	#tiles_to_bytes(ArtTile_ArtUnc_Sonic),d4	; starting VRAM tile
	jmp	(LoadDynPLC).l			; load DPLC

.end:
	rts					; return


;include graphical data for Knuckles in levels

MapUnc_Knuckles:		include		"mappings/sprite/Knuckles.asm"
				even
MapRUnc_Knuckles:		include		"mappings/spriteDPLC/Knuckles.asm"
				even
ArtUnc_Knuckles:		BINCLUDE	"art/uncompressed/Knuckles' art.bin"
    				even

