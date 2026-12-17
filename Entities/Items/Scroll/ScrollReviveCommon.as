// Revival Scroll Utilities

#include "Zombie_AchievementsCommon.as"
#include "Zombie_StatisticsCommon.as"
#include "EquipmentCommon.as"
#include "SpatialNavigator.as"

const f32 revive_scroll_radius = 40.0f;

void server_UseRevivalScroll(CBlob@ scroll, CBlob@ caller, CPlayer@ player, const bool&in self_revive = false)
{
	if (!isServer()) return;

	if (scroll.hasTag("dead")) return;

	u16 revived_count = 0;
	u16 revived_player_count = 0;

	// Reviving self
	if (self_revive)
	{
		if (player !is null)
		{
			Achievement::server_Unlock(Achievement::SecondChance, player);
		}
		server_Revive(scroll, caller, player);
		revived_count++;
		revived_player_count++;
	}

	CBlob@[] blobsInRadius;
	getMap().getBlobsInRadius(caller.getPosition(), revive_scroll_radius, @blobsInRadius);

	const u16 blobsLength = blobsInRadius.length;
	for (u16 i = 0; i < blobsLength; i++)
	{
		CBlob@ b = blobsInRadius[i];
		if (!b.hasTag("dead") || b.hasTag("undead") || b.getTeamNum() != caller.getTeamNum()) continue;

		if (!b.exists("player_username"))
		{
			// Revive bots
			if (b.hasTag("migrant"))
			{
				server_Revive(scroll, b);
				revived_count++;
			}
			continue;
		}

		// Revive dead players from their bodies
		CPlayer@ dead_player = getPlayerByUsername(b.get_string("player_username")); //RunnerDeath.as
		if (dead_player is null || dead_player.getBlob() !is null || dead_player.getTeamNum() != 0) continue;

		server_Revive(scroll, b, dead_player);
		revived_count++;
		revived_player_count++;
	}

	if (revived_count > 0)
	{
		if (player !is null)
		{
			if (revived_player_count >= 3)
			{
				Achievement::server_Unlock(Achievement::Savior, player);
			}
			Statistics::server_Add("scrolls_used", 1, player);
		}

		scroll.Tag("dead");
		scroll.server_Die();
	}
}

CBlob@ server_Revive(CBlob@ scroll, CBlob@ caller, CPlayer@ player = null)
{
	CBlob@ newBlob = server_CreateBlobNoInit(caller.getName());
	newBlob.server_setTeamNum(caller.getTeamNum());

	Vec2f pos = getRevivePosition(caller, player);
	newBlob.setPosition(pos);

	if (player is null || player.isBot())
	{
		const u32 netid = caller.exists("previous blob netid") ? caller.get_u32("previous blob netid") : caller.getNetworkID();
		newBlob.set_u32("previous blob netid", netid);
	}

	newBlob.Init();

	// Keep inventory
	CInventory@ inv = caller.getInventory();
	if (inv !is null && inv.getItemsCount() > 0)
	{
		caller.MoveInventoryTo(newBlob);
	}

	// Keep equipment
	server_TransferEquipment(caller, newBlob);

	if (player !is null)
	{
		newBlob.server_SetPlayer(player);
		newBlob.server_SetHealth(newBlob.getInitialHealth() * 2.0f);
	}

	caller.server_Die();

	CBitStream stream;
	stream.write_Vec2f(pos);
	scroll.SendCommand(scroll.getCommandID("client_revive"), stream);

	return newBlob;
}

void ReviveEffects(Vec2f pos)
{
	ParticleZombieLightning(pos);
	Sound::Play("MagicWand.ogg", pos);

	for (u8 i = 0; i < 20; i++)
	{
		Vec2f vel = getRandomVelocity(-90.0f, 4, 360.0f);
		ParticleAnimated("HealParticle", pos, vel, float(XORRandom(360)), 1.2f, 4, 0, false);
	}
}

Vec2f getRevivePosition(CBlob@ caller, CPlayer@ player)
{
	CMap@ map = getMap();
	Vec2f pos = caller.getPosition();

	// If voided, revive at dormitory
	if (pos.y > map.getMapDimensions().y - map.tilesize * 3)
	{
		CBlob@[] dorms;
		if (getBlobsByName("dorm", @dorms))
		{
			if (player !is null)
			{
				Achievement::server_Unlock(Achievement::ReturningFromHell, player);
			}

			return dorms[XORRandom(dorms.length)].getPosition();
		}
	}

	// If stuck in walls, move to nearest available space to avoid map collision
	Navigator navigator(pos);
	navigator.proximity = 200.0f;
	navigator.cost_evaluators = { @getClosenessCost, @getRandomCost };
	navigator.valid_evaluators = { @isInMap, @isOpenSpace };
	if (!navigator.isValid(navigator.origin))
	{
		return navigator.getBestPositionFromOrigin(navigator.proximity);
	}
	return pos;
}

CBlob@ getReviveScroll(CBlob@ holder)
{
	// See if our carried blob is a revival scroll
	CBlob@ carried = holder.getCarriedBlob();
	if (carried !is null && carried.hasCommandID("server_revive")) return carried;

	// Check inventory for a revival scroll
	CInventory@ inventory = holder.getInventory();
	if (inventory !is null)
	{
		for (u16 i = 0; i < inventory.getItemsCount(); ++i)
		{
			CBlob@ blob = inventory.getItem(i);
			if (blob.hasCommandID("server_revive")) return blob;
		}
	}

	return null;
}

CBlob@ getReviveScrollHolder(CBlob@ scroll)
{
	CBlob@ blob = scroll.getInventoryBlob();
	if (blob !is null) return blob;

	AttachmentPoint@ point = scroll.getAttachments().getAttachmentPointByName("PICKUP");
	return point.getOccupied();
}
