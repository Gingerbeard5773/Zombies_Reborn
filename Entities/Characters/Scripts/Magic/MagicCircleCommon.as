// Magic Circle Common
// Gingerbeard @ April 25, 2026

shared class MagicCircleLayer
{
	string file_name = "MagicCircle0.png";
	f32 scale = 1.0f;
	f32 rotation = 0.0f;
	f32 rotation_speed = 2.0f;
	f32 z = -30.0f;
	SColor col;

	MagicCircleLayer(const string&in file_name, const f32&in scale = 1.0f, const f32&in rotation_speed = 0.0f, SColor&in col = color_white)
	{
		this.file_name = getFilenameWithoutExtension(file_name);
		this.scale = scale;
		this.rotation_speed = rotation_speed;
		this.col = col;
	}

	void SetupTexture()
	{
		if (Texture::exists(file_name)) return;

		if (!Texture::createFromFile(file_name, file_name+".png"))
		{
			error("Failed to create magic circle texture: "+file_name);
		}
	}
}

shared class MagicCircle
{
	Vec2f position;
	f32 scale_speed = 0.05f;
	f32 current_scale = 0.0f;
	f32 target_scale = 1.0f;

	MagicCircleLayer@[] layers;

	MagicCircle(const f32&in scale_speed = 0.05f, const f32&in target_scale = 1.0f)
	{
		this.scale_speed = scale_speed;
		this.target_scale = target_scale;
	}

	void AddLayer(MagicCircleLayer@ layer)
	{
		layers.push_back(layer);
	}

	void Setup(CBlob@ caster)
	{
		if (!isClient()) return;

		for (int i = 0; i < layers.length; i++)
		{
			MagicCircleLayer@ layer = layers[i];
			layer.SetupTexture();
		}

		MagicCircle@[]@ circles;
		if (caster.get("magic_circles", @circles))
		{
			circles.push_back(this);
		}
		else
		{
			MagicCircle@[] new_circles;
			new_circles.push_back(this);
			caster.set("magic_circles", new_circles);
		}
	}

	void Tick(CBlob@ caster)
	{
		for (int i = 0; i < layers.length; i++)
		{
			MagicCircleLayer@ layer = layers[i];
			layer.rotation = (layer.rotation + layer.rotation_speed) % 360;
		}
	}

	void Remove(CBlob@ caster)
	{
		MagicCircle@[]@ circles;
		if (caster.get("magic_circles", @circles))
		{
			int index = circles.find(this);
			if (index != -1)
			{
				circles.erase(index);
			}
		}

		current_scale = 0.0f;
	}

	bool opEquals(MagicCircle@ other)
	{
		return this is other;
	}
}
