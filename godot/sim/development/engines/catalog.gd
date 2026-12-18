# 由 migration/engine-catalog/extract.mjs 从原版引擎和平台任务表生成。
extends RefCounted

const FEATURES: Dictionary = {
	"2d_projection": {
		"workField": "software",
		"requiresResearch": false,
		"noIssues": true,
		"workAmount": 50,
		"category": "projection",
		"id": "2d_projection",
		"taskID": "engine_task",
		"minimumLevel": 5,
		"display": "2D Projection",
		"statAffector": {
			"id": "performance",
			"amount": -1
		},
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"gameQuality": {
			"graphics": 5
		}
	},
	"3d_projection": {
		"workField": "software",
		"workAmount": 110,
		"id": "3d_projection",
		"requiresResearch": true,
		"noIssues": true,
		"licensingAttractiveness": 1.5,
		"category": "projection",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 15,
		"display": "3D Projection",
		"statAffector": {
			"id": "performance",
			"amount": -2
		},
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"releaseDate": {
			"year": 1990,
			"month": 2
		},
		"gameQuality": {
			"graphics": 10
		}
	},
	"particle_systems": {
		"workAmount": 100,
		"computerLevelRequirement": 3,
		"id": "particle_systems",
		"noIssues": true,
		"licensingAttractiveness": 1.5,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"implementation": "game_particle_effects",
		"minimumLevel": 15,
		"display": "Particle systems",
		"statAffector": {
			"id": "easeOfUse",
			"amount": -1
		},
		"description": [
			{
				"text": "Particle systems allow for rapid creation of complex particle effects.",
				"font": "pix20"
			},
			{
				"text": "Implementing this feature will increase the Graphics score.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"releaseDate": {
			"year": 1997,
			"month": 6
		}
	},
	"supersampling": {
		"computerLevelRequirement": 4,
		"id": "supersampling",
		"workField": "software",
		"requiresResearch": true,
		"noIssues": true,
		"workAmount": 100,
		"category": "visual_features",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 15,
		"display": "Native supersampling support",
		"description": [
			{
				"text": "Some people are obsessed with good graphics.",
				"font": "pix20"
			},
			{
				"text": "Adding native supersampling support to an engine will increase the Graphics score by a bit.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"releaseDate": {
			"year": 2002,
			"month": 3
		},
		"gameQuality": {
			"graphics": 10
		}
	},
	"global_illumination": {
		"licensingAttractiveness": 2,
		"id": "global_illumination",
		"workField": "software",
		"noIssues": true,
		"workAmount": 200,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"computerLevelRequirement": 5,
		"category": "visual_features",
		"implementation": "game_global_illumination",
		"minimumLevel": 65,
		"display": "Real-time global illumination",
		"description": [
			{
				"text": "Simulates rays of light bouncing off surfaces.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"statAffector": {
			"id": "performance",
			"amount": -4
		},
		"releaseDate": {
			"year": 2007,
			"month": 3
		},
		"gameQuality": {
			"graphics": 40
		}
	},
	"ambient_occlusion": {
		"licensingAttractiveness": 2,
		"workAmount": 100,
		"id": "ambient_occlusion",
		"noIssues": true,
		"computerLevelRequirement": 5,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"implementation": "game_ambient_occlusion",
		"minimumLevel": 40,
		"display": "Ambient occlusion",
		"description": [
			{
				"text": "Ambient occlusion provides an approximation of indirect lighting.",
				"font": "pix20"
			},
			{
				"text": "Incorporating this feature will increase the Graphics score by a bit.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"statAffector": {
			"id": "performance",
			"amount": -2
		},
		"requirements": {
			"per_pixel_lighting": true
		},
		"releaseDate": {
			"year": 2006,
			"month": 5
		},
		"gameQuality": {
			"graphics": 20
		}
	},
	"baked_lighting": {
		"noIssues": true,
		"computerLevelRequirement": 2,
		"licensingAttractiveness": 1.5,
		"workAmount": 100,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"id": "baked_lighting",
		"minimumLevel": 25,
		"display": "Baked lighting",
		"description": [
			{
				"text": "Baked lighting can provide lighting quality similar to global illumination, however it is completely static.",
				"font": "pix20"
			},
			{
				"text": "Incorporating this feature will increase the Graphics score by a bit.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"statAffector": {
			"id": "performance",
			"amount": -1
		},
		"releaseDate": {
			"year": 1993,
			"month": 2
		},
		"gameQuality": {
			"graphics": 15
		}
	},
	"subsurface_scattering": {
		"licensingAttractiveness": 2,
		"workAmount": 100,
		"computerLevelRequirement": 5,
		"noIssues": true,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"id": "subsurface_scattering",
		"minimumLevel": 60,
		"display": "Subsurface scattering",
		"description": [
			{
				"text": "Provides more realistic shading of surfaces that light can penetrate.",
				"font": "pix20"
			},
			{
				"text": "Incorporating this feature will increase the Graphics score.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"statAffector": {
			"id": "performance",
			"amount": -3
		},
		"requirements": {
			"per_pixel_lighting": true
		},
		"releaseDate": {
			"year": 2007,
			"month": 3
		},
		"gameQuality": {
			"graphics": 25
		}
	},
	"shadowmaps": {
		"noIssues": true,
		"licensingAttractiveness": 2,
		"workField": "software",
		"workAmount": 100,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"computerLevelRequirement": 4,
		"category": "visual_features",
		"id": "shadowmaps",
		"minimumLevel": 60,
		"display": "Shadowmaps",
		"description": [
			{
				"text": "Adds shadows that can be cast dynamically from any point in the game world.",
				"font": "pix20"
			},
			{
				"text": "Incorporating this feature will increase the Graphics score.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"statAffector": {
			"id": "performance",
			"amount": -2
		},
		"requirements": {
			"per_pixel_lighting": true
		},
		"releaseDate": {
			"year": 2003,
			"month": 6
		},
		"gameQuality": {
			"graphics": 25
		}
	},
	"texture_streaming": {
		"workAmount": 100,
		"computerLevelRequirement": 5,
		"noIssues": true,
		"licensingAttractiveness": 1.5,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"id": "texture_streaming",
		"minimumLevel": 25,
		"display": "Texture streaming",
		"description": [
			{
				"text": "Texture streaming is a very useful feature for reducing video memory usage.",
				"font": "pix20"
			},
			{
				"text": "Incorporating this feature will increase sales by a bit.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"statAffector": {
			"id": "performance",
			"amount": -2.5
		},
		"releaseDate": {
			"year": 2006,
			"month": 5
		},
		"gameQuality": {
			"graphics": 10
		}
	},
	"lens_flare": {
		"computerLevelRequirement": 3,
		"workField": "software",
		"requiresResearch": true,
		"noIssues": true,
		"workAmount": 100,
		"category": "visual_features",
		"id": "lens_flare",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 15,
		"display": "Lens flare",
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"statAffector": {
			"id": "performance",
			"amount": -0.5
		},
		"releaseDate": {
			"year": 1996,
			"month": 3
		},
		"gameQuality": {
			"graphics": 5
		}
	},
	"per_vertex_lighting": {
		"workAmount": 100,
		"computerLevelRequirement": 2,
		"licensingAttractiveness": 1.5,
		"noIssues": true,
		"taskID": "engine_task",
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"id": "per_vertex_lighting",
		"minimumLevel": 25,
		"display": "Per-vertex lighting",
		"outdatedTechTime": 2400,
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"description": [
			{
				"text": "A must-have minimum for any 3D game.",
				"font": "pix20"
			}
		],
		"releaseDate": {
			"year": 1991,
			"month": 4
		},
		"statAffector": {
			"id": "performance",
			"amount": -1.5
		},
		"gameQuality": {
			"graphics": 40
		}
	},
	"per_pixel_lighting": {
		"computerLevelRequirement": 4,
		"workAmount": 100,
		"licensingAttractiveness": 2,
		"noIssues": true,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"id": "per_pixel_lighting",
		"minimumLevel": 25,
		"display": "Per-pixel lighting",
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"description": [
			{
				"text": "Unlocks a wide variety of various graphical features for implementation.",
				"font": "pix20"
			}
		],
		"releaseDate": {
			"year": 2000,
			"month": 11
		},
		"statAffector": {
			"id": "performance",
			"amount": -3
		},
		"gameQuality": {
			"graphics": 40
		}
	},
	"normal_mapping": {
		"workAmount": 100,
		"computerLevelRequirement": 4,
		"noIssues": true,
		"licensingAttractiveness": 1.5,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"id": "normal_mapping",
		"minimumLevel": 30,
		"display": "Normal mapping",
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"description": [
			{
				"text": "Provides a visual effect that can be used to simulate bumps and dents on a surface.",
				"font": "pix20"
			}
		],
		"requirements": {
			"per_pixel_lighting": true
		},
		"releaseDate": {
			"year": 2001,
			"month": 3
		},
		"statAffector": {
			"id": "performance",
			"amount": -2
		},
		"gameQuality": {
			"graphics": 20
		}
	},
	"environment_mapping": {
		"workAmount": 100,
		"computerLevelRequirement": 3,
		"noIssues": true,
		"licensingAttractiveness": 1.5,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"id": "environment_mapping",
		"minimumLevel": 35,
		"display": "Environment mapping",
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"description": [
			{
				"text": "Allows to draw pre-rendered reflections onto surfaces that would reflect light in real life.",
				"font": "pix20"
			}
		],
		"requirements": {
			"per_pixel_lighting": true
		},
		"releaseDate": {
			"year": 2001,
			"month": 10
		},
		"statAffector": {
			"id": "performance",
			"amount": -2
		},
		"gameQuality": {
			"graphics": 20
		}
	},
	"specular_mapping": {
		"licensingAttractiveness": 1.5,
		"workField": "software",
		"noIssues": true,
		"workAmount": 100,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"computerLevelRequirement": 4,
		"category": "visual_features",
		"id": "specular_mapping",
		"minimumLevel": 40,
		"display": "Specular mapping",
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"description": [
			{
				"text": "Offers an effect which simulates specular reflections on a per-surface basis.",
				"font": "pix20"
			}
		],
		"requirements": {
			"per_pixel_lighting": true
		},
		"releaseDate": {
			"year": 2002,
			"month": 10
		},
		"statAffector": {
			"id": "performance",
			"amount": -2
		},
		"gameQuality": {
			"graphics": 20
		}
	},
	"parallax_mapping": {
		"licensingAttractiveness": 1.5,
		"workField": "software",
		"noIssues": true,
		"workAmount": 100,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"computerLevelRequirement": 4,
		"category": "visual_features",
		"id": "parallax_mapping",
		"minimumLevel": 40,
		"display": "Parallax mapping",
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"description": [
			{
				"text": "Provides an illusion of depth for surfaces like brick walls, holes, etc.",
				"font": "pix20"
			}
		],
		"requirements": {
			"per_pixel_lighting": true
		},
		"releaseDate": {
			"year": 2004,
			"month": 11
		},
		"statAffector": {
			"id": "performance",
			"amount": -3
		},
		"gameQuality": {
			"graphics": 20
		}
	},
	"bloom": {
		"licensingAttractiveness": 1.5,
		"workField": "software",
		"noIssues": true,
		"workAmount": 100,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"computerLevelRequirement": 4,
		"category": "visual_features",
		"id": "bloom",
		"minimumLevel": 25,
		"display": "Bloom",
		"description": [
			{
				"text": "An effect which simulates glowing of very bright surfaces.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"requirements": {
			"per_pixel_lighting": true
		},
		"releaseDate": {
			"year": 2000,
			"month": 12
		},
		"statAffector": {
			"id": "performance",
			"amount": -1.5
		},
		"gameQuality": {
			"graphics": 20
		}
	},
	"depth_of_field": {
		"licensingAttractiveness": 1.5,
		"workField": "software",
		"noIssues": true,
		"workAmount": 100,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"computerLevelRequirement": 4,
		"category": "visual_features",
		"id": "depth_of_field",
		"minimumLevel": 30,
		"display": "Depth of Field",
		"description": [
			{
				"text": "An effect which simulates out-of-focus blurring.",
				"font": "pix20"
			}
		],
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"requirements": {
			"per_pixel_lighting": true
		},
		"releaseDate": {
			"year": 2001,
			"month": 1
		},
		"statAffector": {
			"id": "performance",
			"amount": -2
		},
		"gameQuality": {
			"graphics": 20
		}
	},
	"virtual_reality": {
		"implementation": "game_virtual_reality",
		"computerLevelRequirement": 3,
		"workAmount": 50,
		"noIssues": true,
		"licensingAttractiveness": 2,
		"taskID": "engine_task",
		"neverOutdated": true,
		"requiresResearch": true,
		"workField": "software",
		"category": "visual_features",
		"id": "virtual_reality",
		"minimumLevel": 30,
		"display": "Virtual reality headsets",
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"description": [
			{
				"text": "VR headsets allow for a much more immersive gameplay experience.",
				"font": "pix20"
			}
		],
		"statAffector": {
			"id": "easeOfUse",
			"amount": -2
		},
		"releaseDate": {
			"year": 1995,
			"month": 7
		},
		"gameQuality": {
			"graphics": 15
		}
	},
	"multi_monitor": {
		"computerLevelRequirement": 3,
		"workField": "software",
		"noIssues": true,
		"workAmount": 100,
		"category": "visual_features",
		"id": "multi_monitor",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "Native multi-monitor support",
		"specBoost": {
			"id": "rendering",
			"boost": 1.15
		},
		"releaseDate": {
			"year": 2000,
			"month": 3
		},
		"gameQuality": {
			"graphics": 10
		}
	},
	"single_channel_audio": {
		"workField": "software",
		"id": "single_channel_audio",
		"noIssues": true,
		"optionCategory": "audio_channels",
		"workAmount": 50,
		"category": "audio",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 10,
		"display": "Single-channel audio",
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"statAffector": {
			"id": "easeOfUse",
			"amount": -1
		},
		"gameQuality": {
			"sound": 10
		}
	},
	"double_channel_audio": {
		"workField": "software",
		"workAmount": 100,
		"id": "double_channel_audio",
		"noIssues": true,
		"optionCategory": "audio_channels",
		"requiresResearch": true,
		"licensingAttractiveness": 2,
		"category": "audio",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "Dual-channel audio",
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"statAffector": {
			"id": "easeOfUse",
			"amount": -2
		},
		"releaseDate": {
			"year": 1988,
			"month": 4
		},
		"gameQuality": {
			"sound": 20
		}
	},
	"multi_channel_audio": {
		"workField": "software",
		"workAmount": 150,
		"id": "multi_channel_audio",
		"noIssues": true,
		"optionCategory": "audio_channels",
		"requiresResearch": true,
		"licensingAttractiveness": 3,
		"category": "audio",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 30,
		"display": "Multi-channel audio",
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"statAffector": {
			"id": "easeOfUse",
			"amount": -3
		},
		"releaseDate": {
			"year": 1992,
			"month": 7
		},
		"gameQuality": {
			"sound": 30
		}
	},
	"hdr_audio": {
		"workField": "software",
		"workAmount": 100,
		"id": "hdr_audio",
		"noIssues": true,
		"requiresResearch": true,
		"licensingAttractiveness": 1.5,
		"category": "audio",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "HDR audio",
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"statAffector": {
			"id": "easeOfUse",
			"amount": -2
		},
		"description": [
			{
				"text": "A system which simulates sound loudness.",
				"font": "pix20"
			}
		],
		"releaseDate": {
			"year": 1996,
			"month": 3
		},
		"gameQuality": {
			"sound": 15
		}
	},
	"dynamic_music_system": {
		"workField": "software",
		"workAmount": 100,
		"id": "dynamic_music_system",
		"noIssues": true,
		"licensingAttractiveness": 1.5,
		"category": "audio",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "Dynamic music system",
		"statAffector": {
			"id": "easeOfUse",
			"amount": -2
		},
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"description": [
			{
				"text": "A system which allows for playback of specific music tracks in specific situations.",
				"font": "pix20"
			}
		],
		"gameQuality": {
			"sound": 5
		}
	},
	"gamepad": {
		"workField": "software",
		"id": "gamepad",
		"licensingAttractiveness": 1.5,
		"requiresResearch": true,
		"workAmount": 50,
		"noIssues": true,
		"category": "input",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 10,
		"display": "Gamepad support",
		"statAffector": {
			"id": "easeOfUse",
			"amount": -2
		},
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"releaseDate": {
			"year": 1991,
			"month": 5
		},
		"description": [
			{
				"text": "Gamepad support is a necessity for any multi-platform engine.",
				"font": "pix20"
			},
			{
				"text": "Additionally, will slightly boost sales on the PC market.",
				"font": "pix20"
			}
		],
		"gameQuality": {
			"gameplay": 10
		}
	},
	"joystick": {
		"noIssues": true,
		"licensingAttractiveness": 1.5,
		"penalty": 0.025,
		"workAmount": 50,
		"taskID": "engine_task",
		"neverOutdated": true,
		"penaltyYear": 2001,
		"workField": "software",
		"fact": "joystick_importance_revealed_for",
		"category": "input",
		"id": "joystick",
		"minimumLevel": 10,
		"display": "Joystick support",
		"statAffector": {
			"id": "easeOfUse",
			"amount": -2
		},
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"releaseDate": {
			"year": 1997,
			"month": 5
		},
		"gameQuality": {
			"gameplay": 10
		},
		"applicableGenrePenalty": {
			"simulation": {
				"military": true
			}
		},
		"penaltyText": {
			"simulation": {
				"military": "having joystick support for a military simulation game seems like a no-brainer... unfortunately this game does not have it"
			}
		}
	},
	"racing_wheel": {
		"noIssues": true,
		"licensingAttractiveness": 1.5,
		"penalty": 0.025,
		"workAmount": 50,
		"taskID": "engine_task",
		"neverOutdated": true,
		"penaltyYear": {
			"simulation": {
				"racing": 1994,
				"military": 2003
			}
		},
		"workField": "software",
		"fact": "revealed_importance_for_racing_wheel",
		"category": "input",
		"id": "racing_wheel",
		"minimumLevel": 10,
		"display": "Racing wheel support",
		"statAffector": {
			"id": "easeOfUse",
			"amount": -2
		},
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"releaseDate": {
			"year": 1990,
			"month": 4
		},
		"gameQuality": {
			"gameplay": 10
		},
		"applicableGenrePenalty": {
			"simulation": {
				"military": true
			}
		},
		"penaltyText": {
			"simulation": {
				"military": "while racing wheel support is not needed in a military simulation game, it would have been nice to have it",
				"racing": "a racing simulation game with no racing wheel support is like a military simulation game with no guns"
			}
		},
		"requiresResearch": true,
		"description": [
			{
				"text": "Supporting racing wheels will increase sales on all markets when making racing games.",
				"font": "pix20"
			}
		],
		"penaltySize": {
			"simulation": {
				"racing": 0.075,
				"military": 0.01
			}
		}
	},
	"sdk": {
		"workField": "software",
		"id": "sdk",
		"licensingAttractiveness": 1.5,
		"noIssues": true,
		"devSpeedMultiplier": 0.15,
		"workAmount": 150,
		"category": "development",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "Software development kit",
		"statAffector": {
			"id": "integrity",
			"amount": -2
		},
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"releaseDate": {
			"year": 1993,
			"month": 3
		},
		"description": [
			{
				"text": "Increases game development speed by 15%",
				"font": "pix20"
			}
		]
	},
	"cross_platform_support": {
		"workField": "software",
		"id": "cross_platform_support",
		"licensingAttractiveness": 2,
		"noIssues": true,
		"workAmount": 200,
		"category": "development",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 25,
		"display": "Cross-platform support",
		"statAffector": {
			"id": "integrity",
			"amount": -5
		},
		"specBoost": {
			"id": "algorithms",
			"boost": 1.15
		},
		"releaseDate": {
			"year": 1991,
			"month": 2
		},
		"description": [
			{
				"text": "Allows for development of a single game on more than 2 platforms.",
				"font": "pix20"
			}
		]
	},
	"polystation_1_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "polystation_1",
		"workAmount": 200,
		"category": "platform_support",
		"id": "polystation_1_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 25,
		"display": "'Polystation 1' support"
	},
	"polystation_2_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "polystation_2",
		"workAmount": 250,
		"category": "platform_support",
		"id": "polystation_2_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 30,
		"display": "'Polystation 2' support"
	},
	"polystation_3_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "polystation_3",
		"workAmount": 300,
		"category": "platform_support",
		"id": "polystation_3_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 35,
		"display": "'Polystation 3' support"
	},
	"polystation_4_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "polystation_4",
		"workAmount": 350,
		"category": "platform_support",
		"id": "polystation_4_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 40,
		"display": "'Polystation 4' support"
	},
	"polystation_handheld_1_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "polystation_handheld_1",
		"workAmount": 275,
		"category": "platform_support",
		"id": "polystation_handheld_1_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 30,
		"display": "'Polystation Pocket' support"
	},
	"polystation_handheld_2_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "polystation_handheld_2",
		"workAmount": 325,
		"category": "platform_support",
		"id": "polystation_handheld_2_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 35,
		"display": "'Polystation Pocket 2' support"
	},
	"abacaxi_1_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "abacaxi_1",
		"workAmount": 150,
		"category": "platform_support",
		"id": "abacaxi_1_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'Abacaxi SE' support"
	},
	"abacaxi_2_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "abacaxi_2",
		"workAmount": 175,
		"category": "platform_support",
		"id": "abacaxi_2_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'Abacaxi III' support"
	},
	"abacaxi_3_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "abacaxi_3",
		"workAmount": 200,
		"category": "platform_support",
		"id": "abacaxi_3_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 25,
		"display": "'Abacaxi G4' support"
	},
	"abacaxi_4_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "abacaxi_4",
		"workAmount": 225,
		"category": "platform_support",
		"id": "abacaxi_4_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 25,
		"display": "'Abacaxi G5' support"
	},
	"abacaxi_5_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "abacaxi_5",
		"workAmount": 250,
		"category": "platform_support",
		"id": "abacaxi_5_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 30,
		"display": "'Abacaxi Pro' support"
	},
	"abacaxi_6_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "abacaxi_6",
		"workAmount": 300,
		"category": "platform_support",
		"id": "abacaxi_6_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 40,
		"display": "'Abacaxi Master' support"
	},
	"agari_platform_1_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "agari_platform_1",
		"workAmount": 300,
		"category": "platform_support",
		"id": "agari_platform_1_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'HEGHS' support"
	},
	"agari_platform_2_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "agari_platform_2",
		"workAmount": 350,
		"category": "platform_support",
		"id": "agari_platform_2_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 25,
		"display": "'HEGHS 2.0' support"
	},
	"agari_platform_3_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "agari_platform_3",
		"workAmount": 300,
		"category": "platform_support",
		"id": "agari_platform_3_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 30,
		"display": "'Puma' support"
	},
	"agari_platform_4_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "agari_platform_4",
		"workAmount": 250,
		"category": "platform_support",
		"id": "agari_platform_4_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 35,
		"display": "'X.Y.U' support"
	},
	"agari_platform_5_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "agari_platform_5",
		"workAmount": 225,
		"category": "platform_support",
		"id": "agari_platform_5_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 40,
		"display": "'Bear' support"
	},
	"agari_platform_6_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "agari_platform_6",
		"workAmount": 200,
		"category": "platform_support",
		"id": "agari_platform_6_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 35,
		"display": "'Ultra' support"
	},
	"mega_platform_1_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mega_platform_1",
		"workAmount": 200,
		"category": "platform_support",
		"id": "mega_platform_1_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 25,
		"display": "'Mega Origin' support"
	},
	"mega_platform_2_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mega_platform_2",
		"workAmount": 250,
		"category": "platform_support",
		"id": "mega_platform_2_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 25,
		"display": "'Mega Jupiter' support"
	},
	"mega_platform_3_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mega_platform_3",
		"workAmount": 300,
		"category": "platform_support",
		"id": "mega_platform_3_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 30,
		"display": "'Mega Expand' support"
	},
	"mega_platform_4_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mega_platform_4",
		"workAmount": 350,
		"category": "platform_support",
		"id": "mega_platform_4_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 35,
		"display": "'Mega Horizon' support"
	},
	"mega_platform_5_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mega_platform_5",
		"workAmount": 300,
		"category": "platform_support",
		"id": "mega_platform_5_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 40,
		"display": "'Mega Beyond' support"
	},
	"mega_platform_6_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mega_platform_6",
		"workAmount": 275,
		"category": "platform_support",
		"id": "mega_platform_6_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 45,
		"display": "'Mega Forever' support"
	},
	"mintmendo_platform_1_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_platform_1",
		"workAmount": 200,
		"category": "platform_support",
		"id": "mintmendo_platform_1_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'M-EM' support"
	},
	"mintmendo_platform_2_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_platform_2",
		"workAmount": 250,
		"category": "platform_support",
		"id": "mintmendo_platform_2_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 30,
		"display": "'M-EMS' support"
	},
	"mintmendo_platform_3_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_platform_3",
		"workAmount": 275,
		"category": "platform_support",
		"id": "mintmendo_platform_3_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 35,
		"display": "'Mintmendo 128' support"
	},
	"mintmendo_platform_4_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_platform_4",
		"workAmount": 300,
		"category": "platform_support",
		"id": "mintmendo_platform_4_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 40,
		"display": "'E-Cube' support"
	},
	"mintmendo_platform_5_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_platform_5",
		"workAmount": 325,
		"category": "platform_support",
		"id": "mintmendo_platform_5_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 45,
		"display": "'Voo' support"
	},
	"mintmendo_platform_6_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_platform_6",
		"workAmount": 350,
		"category": "platform_support",
		"id": "mintmendo_platform_6_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 50,
		"display": "'VooDoo' support"
	},
	"mintmendo_handheld_1_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_handheld_1",
		"workAmount": 200,
		"category": "platform_support",
		"id": "mintmendo_handheld_1_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'Play&Go' support"
	},
	"mintmendo_handheld_2_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_handheld_2",
		"workAmount": 300,
		"category": "platform_support",
		"id": "mintmendo_handheld_2_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'VirtualWorld' support"
	},
	"mintmendo_handheld_3_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_handheld_3",
		"workAmount": 250,
		"category": "platform_support",
		"id": "mintmendo_handheld_3_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'Play&Go 2' support"
	},
	"mintmendo_handheld_4_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_handheld_4",
		"workAmount": 300,
		"category": "platform_support",
		"id": "mintmendo_handheld_4_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'Play&Go ES' support"
	},
	"mintmendo_handheld_5_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_handheld_5",
		"workAmount": 350,
		"category": "platform_support",
		"id": "mintmendo_handheld_5_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'Play&Go ES 3D' support"
	},
	"mintmendo_handheld_6_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "mintmendo_handheld_6",
		"workAmount": 400,
		"category": "platform_support",
		"id": "mintmendo_handheld_6_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 20,
		"display": "'Play&Go SWAP' support"
	},
	"pineapple_phone_1_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "pineapple_phone_1",
		"workAmount": 100,
		"category": "platform_support",
		"id": "pineapple_phone_1_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 25,
		"display": "'pPhone' support"
	},
	"vertice_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "vertice",
		"workAmount": 250,
		"category": "platform_support",
		"id": "vertice_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 30,
		"display": "'Vertice' support"
	},
	"vertice_x_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "vertice_x",
		"workAmount": 300,
		"category": "platform_support",
		"id": "vertice_x_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 35,
		"display": "'Vertice X' support"
	},
	"vertice_x2_support": {
		"noIssues": true,
		"workField": "software",
		"platformID": "vertice_x2",
		"workAmount": 350,
		"category": "platform_support",
		"id": "vertice_x2_support",
		"taskID": "engine_task",
		"neverOutdated": true,
		"minimumLevel": 40,
		"display": "'Vertice X2' support"
	}
}
