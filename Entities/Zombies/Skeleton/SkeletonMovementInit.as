#include "UndeadMoveCommon.as"

UndeadMoveConsts@ consts = SetupConsts();

UndeadMoveConsts@ SetupConsts()
{
	UndeadMoveConsts consts;
	consts.walkSpeed = 1.8f;

	consts.climbingFactor = 13;

	consts.jumpMaxVel = 2.9f;

	consts.stoppingForce = 0.80f;
	consts.stoppingForceAir = 0.60f;
	consts.stoppingFactor = 1.0f;
	return consts;
}

void onInit(CMovement@ this)
{
	UndeadMoveVars moveVars(consts);
	moveVars.jumpCount = 0;
	moveVars.jumpFactor = 1.0f;
	moveVars.walkFactor = 1.0f;

	CBlob@ blob = this.getBlob();
	blob.set("moveVars", moveVars);
	blob.getShape().getVars().waterDragScale = 30.0f;
	blob.getShape().getConsts().collideWhenAttached = true;
}
