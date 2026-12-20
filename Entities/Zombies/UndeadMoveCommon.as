shared class UndeadMoveVars
{
	s32 jumpCount; //internal counter

	//modifiers
	f32 walkFactor;
	f32 flyFactor;
	f32 jumpFactor;

	UndeadMoveConsts@ consts;
	
	UndeadMoveVars(UndeadMoveConsts@ consts_)
	{
		@consts = consts_;
	}
};

shared class UndeadMoveConsts
{
	//walking
	f32 walkSpeed;

	//climbing
	u8 climbingFactor;

	//jumping
	f32 jumpMaxVel;

	//force applied while... stopping
	f32 stoppingForce;
	f32 stoppingForceAir;
	f32 stoppingFactor;

	//flying
	f32 flySpeed;
};
