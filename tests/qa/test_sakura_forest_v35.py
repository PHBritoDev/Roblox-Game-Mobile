"""Contract tests for the V35 Sakura Forest reconstruction."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
WORLD = (ROOT / "src/server/DreamcoreWorld.server.luau").read_text(encoding="utf-8")


class SakuraForestV35Tests(unittest.TestCase):
    def test_chunked_3d_terrain_and_no_forbidden_properties(self):
        self.assertIn("terrain:WriteVoxels(", WORLD)
        self.assertIn("local function terrainElevation(x, z)", WORLD)
        self.assertNotIn("terrain.Decoration", WORLD)
        self.assertNotIn("terrain.GrassLength", WORLD)

    def test_five_sakura_archetypes_and_zero_ball_foliage(self):
        for archetype in ('"Horizon"', '"Arching"', '"Weeping"', '"Grove"', '"Hero"'):
            self.assertIn(archetype, WORLD)
        self.assertIn('heroModel.Name = "Grande Sakura das Memorias"', WORLD)
        self.assertIn('"Cerne antigo"', WORLD)
        # Tree builder must never use PartType.Ball for foliage
        tree_section = WORLD.split("local function buildSakuraTree", 1)[1].split("world:SetAttribute(\"AssetSource\"", 1)[0]
        self.assertNotIn("PartType.Ball", tree_section)

    def test_multi_sector_3d_landmarks_and_dry_1600_rpg_expansion(self):
        for marker in (
            "Spawn Central — Praca da Grande Sakura",
            "Casa de Melhorias",
            "Sabio das Petalas — NPC Missoes",
            "Arenas do Boss Final — Zona D",
            "BossPalaceTemple",
            "BossToriiGate",
            "JapaneseStoneLantern",
            "Torre do Santuario das Nuvens",
            "ShrineArch",
            "SanctuarySpire",
            "MultiOrbLamp",
            "SilverBush",
            "MagentaBush",
            "CyanFlowers",
            "NaturalBoulder",
            "Runestone",
        ):
            self.assertIn(marker, WORLD)
        self.assertIn('world:SetAttribute("TerrainBounds", "X -800..800 | Z -800..800")', WORLD)

    def test_rpg_systems_blender_assets_and_audio_exist(self):
        for rel in (
            "assets/blender/SakuraRPGAssets.blend",
            "assets/blender/exports/SakuraRPGAssets.fbx",
            "assets/blender/exports/SakuraRPGAssets.glb",
            "tools/blender/build_rpg_assets.py",
            "src/shared/CombatConfig.luau",
            "src/shared/SakuraMeshes/RpgData.luau",
            "src/server/RPGProgression.server.luau",
            "src/server/EnemyAIAndCombat.server.luau",
            "src/client/PlayerMovementAndCombat.client.luau",
            "src/client/CombatVFXAndBossAttachments.client.luau",
            "src/client/DynamicAudio.client.luau",
        ):
            p = ROOT / rel
            self.assertTrue(p.is_file() and p.stat().st_size > 500, f"Missing/empty {rel}")

    def test_mobile_vfx_and_lighting_budget(self):
        self.assertLessEqual(WORLD.count('Instance.new("PointLight")'), 2)  # glow helper + espirito da pedra
        self.assertEqual(len(re.findall(r'glow\("[^"]+"', WORLD)), 4)
        self.assertLessEqual(WORLD.count('Instance.new("ParticleEmitter")'), 3)
        self.assertNotIn("InsertService:LoadAsset", WORLD)
        self.assertNotIn("6933438443", WORLD)
        self.assertNotIn("6432306802", WORLD)

    def test_studio_assets_registry_exists(self):
        studio_assets = ROOT / "src/shared/SakuraMeshes/StudioAssets.luau"
        self.assertTrue(studio_assets.is_file() and studio_assets.stat().st_size > 1_000)
        src = studio_assets.read_text(encoding="utf-8")
        for key in ("HeroSakura", "WideArchSakura", "PurpleSakura", "ShrineArch", "SanctuarySpire", "MultiOrbLamp"):
            self.assertIn(key, src)
        self.assertNotIn("InsertService", src)

    def test_blender_3d_assets_pbr_textures_and_exports_exist(self):
        blend_file = ROOT / "assets/blender/SakuraForestV35.blend"
        builder_script = ROOT / "tools/blender/build_sakura_assets.py"
        self.assertTrue(blend_file.is_file() and blend_file.stat().st_size > 100_000)
        self.assertTrue(builder_script.is_file() and builder_script.stat().st_size > 10_000)

        for stem in ("SakuraHero", "SakuraArching", "SakuraWeeping", "SakuraGrove", "SakuraHorizon", "SakuraProps"):
            fbx = ROOT / f"assets/blender/exports/{stem}.fbx"
            glb = ROOT / f"assets/blender/exports/{stem}.glb"
            self.assertTrue(fbx.is_file() and fbx.stat().st_size > 10_000, f"Missing/empty {fbx}")
            self.assertTrue(glb.is_file() and glb.stat().st_size > 10_000, f"Missing/empty {glb}")

        for tex_name in (
            "sakura_bark_albedo.png",
            "sakura_bark_normal.png",
            "sakura_bark_roughness.png",
            "sakura_blossom_albedo.png",
            "sakura_blossom_normal.png",
            "sakura_blossom_roughness.png",
            "mossy_rock_albedo.png",
            "mossy_rock_normal.png",
            "mossy_rock_roughness.png",
            "woodland_fern_albedo.png",
            "glow_bloom_albedo.png",
        ):
            tex = ROOT / f"assets/blender/textures/{tex_name}"
            self.assertTrue(tex.is_file() and tex.stat().st_size > 1_000, f"Missing/empty {tex}")

    def test_client_blender_mesh_renderer_falling_petals_and_rojo_projects(self):
        for mod_name in (
            "init.luau",
            "Textures.luau",
            "HeroData.luau",
            "ArchingWeepingData.luau",
            "GroveHorizonData.luau",
            "PropsData.luau",
        ):
            mod_path = ROOT / f"src/shared/SakuraMeshes/{mod_name}"
            self.assertTrue(mod_path.is_file() and mod_path.stat().st_size > 500, f"Missing {mod_path}")

        init_src = (ROOT / "src/shared/SakuraMeshes/init.luau").read_text(encoding="utf-8")
        self.assertIn("FixedSize = true", init_src)
        self.assertNotIn("RenderFidelity", init_src)
        self.assertNotIn("InsertService", init_src)

        renderer_path = ROOT / "src/client/SakuraBlenderRenderer.client.luau"
        petals_path = ROOT / "src/client/SakuraFallingPetals.client.luau"
        self.assertTrue(renderer_path.is_file())
        self.assertTrue(petals_path.is_file())
        renderer_src = renderer_path.read_text(encoding="utf-8")
        petals_src = petals_path.read_text(encoding="utf-8")
        self.assertIn("DreamcoreLocalBlenderForest", renderer_src)
        self.assertIn("BlenderTreesRendered", renderer_src)
        self.assertIn("DreamcoreLocalFallingPetals", petals_src)
        self.assertIn("SakuraPetal3D", petals_src)

        proj_texts = [
            (ROOT / name).read_text(encoding="utf-8")
            for name in ("default.project.json", "bundled.project.json", "mobile-premium.project.json")
        ]
        self.assertEqual(len(set(proj_texts)), 1, "Rojo project files diverged")
        self.assertIn('"ReplicatedStorage"', proj_texts[0])
        self.assertIn('"src/shared"', proj_texts[0])
        self.assertNotIn("ServerStorage", proj_texts[0])

    def test_section15_articulated_rigs_locomotion_lockon_and_petal_carpet(self):
        for rel in (
            "src/shared/CharacterRigBuilder.luau",
            "src/shared/AnimationProfiles.luau",
            "src/client/CharacterAnimator.client.luau",
        ):
            p = ROOT / rel
            self.assertTrue(p.is_file() and p.stat().st_size > 1_000, f"Missing/empty {rel}")

        studio_src = (ROOT / "src/shared/SakuraMeshes/StudioAssets.luau").read_text(encoding="utf-8")
        self.assertIn("StudioAssets.RIG_CATALOG", studio_src)
        for rig_key in (
            "PlayerTungTung",
            "EnemyWeak_N2",
            "EnemyStrong_N3",
            "MiniBoss_N4",
            "FinalBoss_N5",
            "MysteriousQuestNPC",
        ):
            self.assertIn(f"{rig_key} = {{", studio_src)

        rpg_data = (ROOT / "src/shared/SakuraMeshes/RpgData.luau").read_text(encoding="utf-8")
        for mesh_key in (
            "SpawnPlaza3D",
            "MiniBossTailSegA",
            "MiniBossTailSegB",
            "FinalBossWing",
            "BossRuneHalo3D",
            "QuestNPCStaff3D",
            "GroundPetalCarpet3D",
            "SlashArc3D",
            "ShockwaveRing3D",
            "DashStreak3D",
        ):
            self.assertIn(f'["{mesh_key}"]', rpg_data)

        self.assertIn("GroundPetalCarpet3D", WORLD)
        self.assertIn("Tapete de Petalas", WORLD)

        client_move = (ROOT / "src/client/PlayerMovementAndCombat.client.luau").read_text(encoding="utf-8")
        self.assertIn("LockOnReticle", client_move)
        self.assertIn("applyDirectionalImpulse", client_move)

        enemy_ai = (ROOT / "src/server/EnemyAIAndCombat.server.luau").read_text(encoding="utf-8")
        self.assertIn("checkObstacleAhead", enemy_ai)
        self.assertIn('Instance.new("Animator")', enemy_ai)


if __name__ == "__main__":
    unittest.main()
