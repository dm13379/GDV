extends RefCounted

const MODES = {
	"scenario_back_in_the_game": [
		"back_in_the_game",
		"back_in_the_game_finish"
	],
	"scenario_console_domination": [
		"console_domination_1",
		"console_domination_2"
	],
	"scenario_developer_commentary": [
		"scenario_developer_commentary",
		"scenario_developer_commentary_outro"
	],
	"scenario_pay_denbts": [
		"pay_denbts"
	],
	"scenario_ravioli_and_pepperoni": [
		"ravioli_and_pepperoni",
		"ravioli_and_pepperoni_finish"
	],
	"story_mode": [
		"getting_started",
		"vroom_vroom",
		"the_journey",
		"on_my_own",
		"climbing_the_ladder",
		"a_formidable_reputation",
		"first_contact_1",
		"an_eye_for_an_eye"
	],
	"tutorial_construction": [
		"tutorial_construction_1",
		"tutorial_construction_employees",
		"tutorial_construction_projects"
	],
	"tutorial_employees": [
		"tutorial_employees_1",
		"tutorial_employees_projects"
	],
	"tutorial_projects": [
		"tutorial_projects_1"
	]
}
const DEFINITIONS = {
	"back_in_the_game": {
		"autoClaim": true,
		"id": "back_in_the_game",
		"icon": "objective_back_in_the_game",
		"name": "Back in the Game",
		"description": "Hire EMPLOYEES employees and reach REP in reputation",
		"failState": {
			"id": "time_limit",
			"dialogueOnFail": "back_in_the_game_timelimit",
			"timeLimit": 4800
		},
		"tracks": [
			[
				{
					"dialogueID": "back_in_the_game_1",
					"id": "finish_dialogue",
					"startDialogue": "back_in_the_game_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "reach_reputation",
					"requiredReputation": 60000
				}
			],
			[
				{
					"id": "have_employees",
					"employeeCount": 60
				}
			]
		],
		"required": [
			1,
			2
		]
	},
	"back_in_the_game_finish": {
		"autoClaim": true,
		"id": "back_in_the_game_finish",
		"icon": "objective_back_in_the_game",
		"name": "Back in the Game",
		"description": "Hire EMPLOYEES employees and reach REP in reputation",
		"requirements": {
			"completedObjectives": [
				"back_in_the_game"
			]
		},
		"tracks": [
			[
				{
					"dialogueID": "back_in_the_game_2",
					"id": "finish_dialogue",
					"startDialogue": "back_in_the_game_2_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				}
			]
		],
		"required": [
			1
		]
	},
	"console_domination_1": {
		"autoClaim": true,
		"id": "console_domination_1",
		"icon": "objective_pay_denbts",
		"name": "Console Domination",
		"description": "Begin work on your first game console",
		"descriptionTwo": "_T(\"CONSOLE_DOMINATION_DESC_2\", \"Finish your first game console\")",
		"descriptionThree": "_T(\"CONSOLE_DOMINATION_DESC_3\", \"Continue with the release of the console\")",
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "studio.EVENTS.CONFIRM_STUDIO_NAME"
				},
				{
					"dialogueID": "console_domination_1",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "console_domination_2",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_2_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROJECTS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROJECTS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.PLATFORMS_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.PLATFORMS"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": "-90",
							"widthOffset": "0.25",
							"elementID": "projectsMenu.ELEMENT_IDS.PLATFORMS",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "platformParts.EVENTS.MENU_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.NEW_PLATFORM_BUTTON"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": "-90",
							"widthOffset": "0.5",
							"elementID": "projectsMenu.ELEMENT_IDS.NEW_PLATFORM_BUTTON",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.BEGUN_WORK_ON_PLATFORM"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "console_domination_3",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_3_1"
				},
				{
					"id": "reach_platform_dev_stage",
					"stage": 2,
					"overrides": {
						"resumeTime": true,
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "console_domination_4",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_4_1",
					"overrides": {
						"unlockActions": [
							"look_for_developers"
						]
					}
				},
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"active_platform"
						],
						"arrow": {
							"elementID": "active_platform",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.DEV_SEARCH_STARTED",
					"overrides": {
						"clickIDs": [
							"playerPlatform.LOOK_FOR_DEVS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 270,
							"widthOffset": "0.25",
							"followElement": true,
							"elementID": "playerPlatform.LOOK_FOR_DEVS_BUTTON_ID",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							],
							"keepOpen": true
						},
						"suppressMainMenu": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "console_domination_5",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_5_1",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.DEV_SEARCH_FINISHED"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "console_domination_6",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_6_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "reach_platform_dev_stage",
					"stage": 3
				},
				{
					"dialogueID": "console_domination_7",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_7_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"active_platform"
						],
						"arrow": {
							"elementID": "active_platform",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.PLATFORM_RELEASED",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "console_domination_8",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_8_1",
					"overrides": {
						"unlockActions": [
							"cancel_platform"
						]
					}
				},
				{
					"id": "wait_for_time",
					"time": 40
				},
				{
					"dialogueID": "console_domination_9",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_9_1",
					"overrides": {
						"unlockActions": [
							"discontinue_platform"
						]
					}
				}
			]
		],
		"required": [
			1
		]
	},
	"console_domination_2": {
		"autoClaim": true,
		"id": "console_domination_2",
		"icon": "objective_pay_denbts",
		"name": "Console Domination",
		"description": "Earn a profit of MONEY within TIME",
		"requirements": {
			"completedObjectives": [
				"console_domination_1"
			]
		},
		"failState": {
			"id": "time_limit",
			"dialogueOnFail": "console_domination_timelimit",
			"timeLimit": 7200
		},
		"tracks": [
			[
				{
					"dialogueID": "console_domination_10",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_10_1"
				},
				{
					"id": "get_platform_funds",
					"amount": 200000000
				},
				{
					"dialogueID": "console_domination_finish",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_finish_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.DEV_BUYOUT"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "console_domination_dev_buyout",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_dev_buyout_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.DEV_BUYOUT"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "console_domination_dev_buyout",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_dev_buyout_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.ARCHITECTURE_PROBLEMS"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "console_domination_architecture_problems",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_architecture_problems_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "playerPlatform.EVENTS.FIRMWARE_CRACK"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "console_domination_firmware_crack",
					"id": "finish_dialogue",
					"startDialogue": "console_domination_firmware_crack_1"
				}
			]
		],
		"required": [
			1
		]
	},
	"scenario_developer_commentary": {
		"autoClaim": true,
		"id": "scenario_developer_commentary",
		"icon": "objective_eye_for_an_eye",
		"name": "Developer Commentary",
		"description": "Play and interact with various systems to trigger developer commentary.",
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "studio.EVENTS.CONFIRM_STUDIO_NAME"
				},
				{
					"dialogueID": "dev_commentary_intro",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_intro_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.ENTER_EXPANSION_MODE"
				},
				{
					"dialogueID": "dev_commentary_building",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_building_1"
				}
			],
			[
				{
					"id": "wait_for_specific_events",
					"events": {
						"studio.expansion.EVENTS.EXPANDED_OFFICE": true,
						"officeBuilding.EVENTS.PURCHASED": true,
						"officeBuilding.EVENTS.FLOOR_PURCHASED": true
					}
				},
				{
					"dialogueID": "dev_commentary_expansion",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_expansion_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "activities.EVENTS.ACTIVITY_FINISHED"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_activities",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_activities_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "developer.EVENTS.INFO_MENU_OPENED"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_employees",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_employees_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "employeeCirculation.EVENTS.OPENED_MENU"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_jobs",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_jobs_1"
				}
			],
			[
				{
					"id": "wait_for_specific_events",
					"events": {
						"gameProject.EVENTS.BEGAN_WORK": true
					},
					"condition": "player"
				},
				{
					"dialogueID": "dev_commentary_games",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_games_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "gameEditions.EVENTS.MENU_OPENED"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_game_editions",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_game_editions_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.ENGINES_TAB_OPENED"
				},
				{
					"dialogueID": "dev_commentary_engines",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_engines_1"
				}
			],
			[
				{
					"id": "wait_for_specific_events",
					"events": {
						"rivalGameCompany.EVENTS.FILL_INTERACTION": true,
						"rivalGameCompany.EVENTS.ATTEMPT_STEAL": true,
						"rivalGameCompany.EVENTS.FAIL_STEAL": true,
						"rivalGameCompany.EVENTS.SUCCEED_STEAL": true,
						"rivalGameCompany.EVENTS.PLAYER_FAIL_STEAL": true,
						"rivalGameCompany.EVENTS.PLAYER_SUCCEED_STEAL": true,
						"rivalGameCompany.EVENTS.THREATENED_PLAYER": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_rivals_interaction",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_rivals_interaction_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "rivalGameCompany.EVENTS.PERFORMED_SLANDER"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_rivals_slander",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_rivals_slander_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "rivalGameCompany.EVENTS.FINISHED_COURT"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_rivals_court",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_rivals_court_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "rivalGameCompany.EVENTS.ASKED_ABOUT_BRIBE"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_rivals_bribes",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_rivals_bribes_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.PLATFORMS_TAB_OPENED"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_platforms",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_platforms_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "platformParts.EVENTS.MENU_OPENED"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_platform_creation",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_platform_creation_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "studio.EVENTS.CHANGED_LOAN"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_loans",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_loans_1"
				}
			],
			[
				{
					"id": "wait_for_specific_events",
					"events": {
						"gameProject.EVENTS.DEVELOPMENT_TYPE_CHANGED": true
					},
					"condition": "mmo"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_mmos",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_mmos_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "interview.EVENTS.FINISHED"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_interviews",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_interviews_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "projectReview.EVENTS.OPENED"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_reviews",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_reviews_1"
				}
			],
			[
				{
					"id": "wait_for_specific_events",
					"events": {
						"studio.EVENTS.OFFERED_BRIBE": true
					},
					"condition": "player"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_bribes",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_bribes_1"
				}
			],
			[
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.ADVERT_MENU_OPENED",
					"condition": "player"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "dev_commentary_adverts",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_adverts_1"
				}
			]
		],
		"required": [
			1,
			2,
			3,
			4,
			5,
			6,
			7,
			8,
			9,
			10,
			11,
			12,
			13,
			14,
			15,
			16,
			17,
			18,
			19,
			20,
			21
		]
	},
	"scenario_developer_commentary_outro": {
		"autoClaim": true,
		"id": "scenario_developer_commentary_outro",
		"icon": "objective_eye_for_an_eye",
		"name": "Developer Commentary",
		"description": "Play and interact with various systems to trigger developer commentary.",
		"requirements": {
			"completedObjectives": [
				"scenario_developer_commentary"
			]
		},
		"tracks": [
			[
				{
					"dialogueID": "dev_commentary_outro",
					"id": "finish_dialogue",
					"startDialogue": "dev_commentary_outro_1"
				}
			]
		],
		"required": [
			1
		]
	},
	"pay_denbts": {
		"autoClaim": true,
		"id": "pay_denbts",
		"icon": "objective_pay_denbts",
		"name": "Pay Debts",
		"description": "Pay off a debt of $DEBT in TIME",
		"failState": {
			"id": "time_limit",
			"dialogueOnFail": "pay_denbts_timelimit",
			"timeLimit": 4800
		},
		"tracks": [
			[
				{
					"dialogueID": "pay_denbts_1",
					"id": "finish_dialogue",
					"startDialogue": "pay_denbts_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "get_funds",
					"amount": 50000000
				},
				{
					"dialogueID": "pay_denbts_2",
					"id": "finish_dialogue",
					"startDialogue": "pay_denbts_2_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				}
			]
		],
		"required": [
			1
		]
	},
	"ravioli_and_pepperoni": {
		"autoClaim": true,
		"id": "ravioli_and_pepperoni",
		"icon": "objective_ravioli_and_pepperoni",
		"name": "Ravioli & Pepperoni",
		"description": "Buy out/make sure \\\"Arts of Electrics\\\" goes bankrupt.",
		"tracks": [
			[
				{
					"dialogueID": "ravioli_and_pepperoni_1",
					"id": "finish_dialogue",
					"startDialogue": "ravioli_and_pepperoni_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "rival_stops_existing",
					"rivalID": "ravioli_and_pepperoni_1"
				}
			],
			[
				{
					"dialogueID": "ravioli_and_pepperoni_coworker_1_1",
					"reputation": 4000,
					"id": "receive_coworker",
					"refuseQuestionID": "ravioli_and_pepperoni_coworker_1_3",
					"employeeConfig": {
						"role": "software_engineer",
						"level": 7
					}
				},
				{
					"dialogueID": "ravioli_and_pepperoni_coworker_2_1",
					"reputation": 8000,
					"id": "receive_coworker",
					"refuseQuestionID": "ravioli_and_pepperoni_coworker_2_3",
					"employeeConfig": {
						"role": "writer",
						"level": 8
					}
				},
				{
					"dialogueID": "ravioli_and_pepperoni_coworker_3_1",
					"reputation": 15000,
					"id": "receive_coworker",
					"refuseQuestionID": "ravioli_and_pepperoni_coworker_2_3",
					"employeeConfig": {
						"role": "artist",
						"level": 9
					}
				},
				{
					"dialogueID": "ravioli_and_pepperoni_coworker_4_1",
					"reputation": 22000,
					"id": "receive_coworker",
					"refuseQuestionID": "ravioli_and_pepperoni_coworker_4_3",
					"employeeConfig": {
						"role": "sound_engineer",
						"level": 9
					}
				},
				{
					"dialogueID": "ravioli_and_pepperoni_coworker_5_1",
					"reputation": 30000,
					"id": "receive_coworker",
					"refuseQuestionID": "ravioli_and_pepperoni_coworker_5_3",
					"employeeConfig": {
						"role": "designer",
						"level": 10
					}
				}
			]
		],
		"required": [
			1
		]
	},
	"ravioli_and_pepperoni_finish": {
		"autoClaim": true,
		"id": "ravioli_and_pepperoni_finish",
		"icon": "objective_ravioli_and_pepperoni",
		"name": "Ravioli & Pepperoni",
		"description": "Buy out/make sure \\\"Arts of Electrics\\\" goes bankrupt.",
		"requirements": {
			"completedObjectives": [
				"ravioli_and_pepperoni"
			]
		},
		"tracks": [
			[
				{
					"dialogueID": "ravioli_and_pepperoni_2",
					"id": "finish_dialogue",
					"startDialogue": "ravioli_and_pepperoni_2_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				}
			]
		],
		"required": [
			1
		]
	},
	"getting_started": {
		"autoClaim": true,
		"id": "getting_started",
		"icon": "objective_getting_started",
		"name": "Getting Started",
		"description": "Construct 1 restroom and 1 work room",
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "studio.EVENTS.CONFIRM_STUDIO_NAME"
				},
				{
					"dialogueID": "getting_started_dialogue",
					"id": "finish_dialogue",
					"startDialogue": "getting_started_dialogue_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "hudBottom.EVENTS.SHOWING_PROPERTY_BUTTONS",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROPERTY_AND_RIVALS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROPERTY_AND_RIVALS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.ENTER_EXPANSION_MODE",
					"overrides": {
						"expandHUD": "property_and_rivals_button",
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROPERTY_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 90,
							"widthOffset": "-1.5",
							"elementID": "hudBottom.PROPERTY_BUTTON_ID",
							"align": "gui.SIDES.LEFT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "have_room_types",
					"roomTypes": {
						"studio.ROOM_TYPES.TOILET": 1,
						"studio.ROOM_TYPES.OFFICE": 1
					},
					"overrides": {
						"expansionRoomTypes": {
							"studio.ROOM_TYPES.TOILET": 1,
							"studio.ROOM_TYPES.OFFICE": 1
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.LEAVE_EXPANSION_MODE"
				}
			]
		],
		"required": [
			1
		]
	},
	"vroom_vroom": {
		"id": "vroom_vroom",
		"icon": "objective_vroom_vroom",
		"autoClaim": true,
		"name": "Vroom Vroom!",
		"description": "Create a game engine",
		"requirements": {
			"completedObjectives": [
				"getting_started"
			]
		},
		"failState": {
			"id": "time_limit",
			"dialogueOnFail": "vroom_vroom_timelimit",
			"timeLimit": 120
		},
		"tracks": [
			[
				{
					"dialogueID": "vroom_vroom_dialogue_1",
					"id": "finish_dialogue",
					"startDialogue": "vroom_vroom_dialogue_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROJECTS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROJECTS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.ENGINES_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.ENGINES"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": "-90",
							"widthOffset": "0.5",
							"elementID": "projectsMenu.ELEMENT_IDS.ENGINES",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "engine.EVENTS.BEGAN_WORK"
				},
				{
					"id": "wait_for_event",
					"disableFailStateOnFinish": true,
					"event": "engine.EVENTS.FINISHED_ENGINE",
					"overrides": {
						"allowTimeAdjustment": true,
						"lockActions": [
							"projectsMenu.OPEN_MENU_ACTION"
						]
					}
				},
				{
					"dialogueID": "vroom_vroom_dialogue_2",
					"id": "finish_dialogue",
					"startDialogue": "vroom_vroom_dialogue_2",
					"overrides": {
						"unlockActions": [
							"projectsMenu.OPEN_MENU_ACTION"
						]
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				}
			]
		],
		"required": [
			1
		]
	},
	"the_journey": {
		"id": "the_journey",
		"icon": "objective_the_journey",
		"autoClaim": true,
		"name": "The Journey",
		"description": "Finish and release your first game",
		"requirements": {
			"completedObjectives": [
				"vroom_vroom"
			]
		},
		"failState": {
			"id": "time_limit",
			"dialogueOnFail": "the_journey_timelimit",
			"timeLimit": 720
		},
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROJECTS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROJECTS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.NEW_GAME_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.NEW_GAME"
						],
						"arrow": {
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true,
							"elementID": "projectsMenu.ELEMENT_IDS.NEW_GAME",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.BEGAN_WORK",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "the_journey_dialogue_1",
					"id": "finish_dialogue",
					"startDialogue": "the_journey_dialogue_1",
					"overrides": {
						"lockActions": [
							"projectsMenu.OPEN_MENU_ACTION"
						]
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.REACHED_RELEASE_STATE"
				},
				{
					"dialogueID": "the_journey_dialogue_qa",
					"id": "finish_dialogue",
					"startDialogue": "the_journey_dialogue_qa",
					"overrides": {
						"lockActions": [
							"projectsMenu.OPEN_MENU_ACTION"
						]
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"arrow": {
							"elementID": "active_game",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "finish_game",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "the_journey_dialogue_2",
					"id": "finish_dialogue",
					"startDialogue": "the_journey_dialogue_2",
					"overrides": {
						"unlockActions": [
							"projectsMenu.OPEN_MENU_ACTION"
						]
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "give_popularity_to_first_project",
					"popularity": 20000,
					"overrides": {
						"unlockActions": [
							"generic_game_interaction"
						]
					}
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"arrow": {
							"elementID": "active_game",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.PRE_RELEASE_VERIFICATION",
					"overrides": {
						"clickIDs": [
							"gameProject.RELEASE_GAME_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 270,
							"widthOffset": 0,
							"followElement": true,
							"elementID": "gameProject.RELEASE_GAME_BUTTON_ID",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								30,
								0
							],
							"keepOpen": true
						},
						"suppressMainMenu": true
					}
				},
				{
					"id": "wait_for_event",
					"disableFailStateOnFinish": true,
					"event": "studio.EVENTS.RELEASED_GAME"
				},
				{
					"dialogueID": "the_journey_dialogue_3",
					"id": "finish_dialogue",
					"startDialogue": "the_journey_dialogue_3"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.NEW_REVIEW",
					"overrides": {
						"resumeTime": true
					}
				},
				{
					"dialogueID": "the_journey_dialogue_4",
					"id": "finish_dialogue",
					"startDialogue": "the_journey_dialogue_4"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "projectReview.EVENTS.OPENED"
				},
				{
					"id": "wait_for_event",
					"event": "projectReview.EVENTS.CLOSED"
				},
				{
					"dialogueID": "the_journey_dialogue_5",
					"id": "finish_dialogue",
					"startDialogue": "the_journey_dialogue_5_1"
				}
			]
		],
		"required": [
			1
		]
	},
	"on_my_own": {
		"id": "on_my_own",
		"icon": "objective_on_my_own",
		"autoClaim": true,
		"name": "On My Own",
		"description": "Earn a total of $800,000 in 4 years time",
		"requirements": {
			"completedObjectives": [
				"the_journey"
			]
		},
		"failState": {
			"id": "time_limit",
			"dialogueOnFail": "on_my_own_timelimit",
			"timeLimit": 960
		},
		"tracks": [
			[
				{
					"dialogueID": "on_my_own_dialogue_1",
					"id": "finish_dialogue",
					"startDialogue": "on_my_own_dialogue_1_1",
					"overrides": {
						"unlockActions": [
							"contract_work",
							"engine_licensing",
							"interviews",
							"generic_project_interaction",
							"game_convention",
							"story_mode_1"
						]
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "get_funds",
					"amount": 800000
				}
			],
			[
				{
					"id": "wait_for_specific_events",
					"events": {
						"gameProject.EVENTS.REACHED_RELEASE_STATE": true,
						"advertisement.EVENTS.STARTED_ADVERTISEMENT": true
					},
					"condition": "advertise"
				},
				{
					"dialogueID": "on_my_own_dialogue_2_1",
					"id": "finish_dialogue",
					"overrides": {
						"quietFunds": 500000
					}
				},
				{
					"id": "wait_for_event",
					"event": "advertisement.EVENTS.STARTED_ADVERTISEMENT"
				}
			],
			[
				{
					"id": "game_off_market"
				},
				{
					"dialogueID": "on_my_own_off_market_dialogue_1",
					"id": "finish_dialogue",
					"startDialogue": "on_my_own_off_market_dialogue_1"
				}
			]
		],
		"required": [
			1
		]
	},
	"climbing_the_ladder": {
		"id": "climbing_the_ladder",
		"icon": "objective_climbing_the_ladder",
		"autoClaim": true,
		"name": "Climbing the Ladder",
		"description": "Expand to 15 employees and make $500,000",
		"requirements": {
			"completedObjectives": [
				"on_my_own"
			]
		},
		"failState": {
			"id": "time_limit",
			"dialogueOnFail": "climbing_the_ladder_timelimit",
			"timeLimit": 720
		},
		"tracks": [
			[
				{
					"dialogueID": "climbing_the_ladder_1",
					"id": "finish_dialogue",
					"startDialogue": "climbing_the_ladder_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "get_funds",
					"amount": 500000
				}
			],
			[
				{
					"id": "have_employees",
					"employeeCount": 15
				}
			]
		],
		"required": [
			1,
			2
		]
	},
	"a_formidable_reputation": {
		"autoClaim": true,
		"id": "a_formidable_reputation",
		"icon": "objective_formidable_reputation",
		"name": "A Formidable Reputation",
		"description": "Reach 20,000 in reputation points",
		"requirements": {
			"completedObjectives": [
				"climbing_the_ladder"
			]
		},
		"tracks": [
			[
				{
					"dialogueID": "climbing_the_ladder_2",
					"id": "finish_dialogue",
					"startDialogue": "climbing_the_ladder_2_1"
				}
			],
			[
				{
					"id": "reach_reputation",
					"requiredReputation": 20000
				}
			],
			[
				{
					"id": "wait_for_bad_game"
				},
				{
					"dialogueID": "a_formidable_reputation_1",
					"id": "finish_dialogue",
					"startDialogue": "a_formidable_reputation_1_1"
				}
			]
		],
		"required": [
			1,
			2
		]
	},
	"first_contact_1": {
		"autoClaim": true,
		"id": "first_contact_1",
		"icon": "objective_first_contact",
		"name": "First Contact",
		"description": "Continue advancing through the video game industry",
		"requirements": {
			"completedObjectives": [
				"a_formidable_reputation"
			]
		},
		"tracks": [
			[
				{
					"dialogueID": "first_contact_1",
					"id": "finish_dialogue",
					"startDialogue": "first_contact_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"unlockActions": [
							"rival_game_companies"
						],
						"updateRivalPaychecks": true
					}
				}
			]
		],
		"required": [
			1
		]
	},
	"an_eye_for_an_eye": {
		"autoClaim": true,
		"id": "an_eye_for_an_eye",
		"icon": "objective_eye_for_an_eye",
		"name": "An Eye for an Eye",
		"description": "Steal an employee from your rival",
		"descriptionNonDisclosing": "_T(\"AN_EYE_FOR_AN_EYE_DESCRIPTION_2\", \"Continue building up your studio\")",
		"requirements": {
			"completedObjectives": [
				"first_contact_1"
			]
		},
		"tracks": [
			[
				{
					"id": "wait_for_specific_events",
					"events": {
						"rivalGameCompany.EVENTS.SUCCEED_STEAL": true,
						"rivalGameCompany.EVENTS.FAIL_STEAL": true
					},
					"overrides": {
						"allowRivalSlander": false,
						"lockActions": [
							"rivalGameCompanies.FULL_RIVAL_DIALOGUES",
							"rivalGameCompanies.INSTANT_COURT_BUTTONS"
						]
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "an_eye_for_an_eye_1",
					"id": "finish_dialogue",
					"startDialogue": "an_eye_for_an_eye_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"unlockActions": [
							"player_steal_employees"
						],
						"playerEmployeeStealChanceMult": 10000,
						"updateRivalPaychecks": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "hudBottom.EVENTS.SHOWING_PROPERTY_BUTTONS",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROPERTY_AND_RIVALS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROPERTY_AND_RIVALS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "rivalGameCompanies.EVENTS.OPENED_MENU",
					"overrides": {
						"expandHUD": "property_and_rivals_button",
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.RIVALS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 90,
							"widthOffset": "-1.5",
							"elementID": "hudBottom.RIVALS_BUTTON_ID",
							"align": "gui.SIDES.LEFT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "steal_employees",
					"amount": 1,
					"overrides": {
						"resumeTime": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "rivalGameCompany.EVENTS.THREATENED_PLAYER"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "an_eye_for_an_eye_2",
					"id": "finish_dialogue",
					"startDialogue": "an_eye_for_an_eye_2_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"playerEmployeeStealChanceMult": 1
					}
				},
				{
					"id": "steal_employees",
					"amount": 2
				},
				{
					"id": "wait_for_event",
					"event": "timeline.EVENTS.NEW_WEEK"
				},
				{
					"dialogueID": "story_mode_call_from_rival_1",
					"id": "finish_dialogue",
					"startDialogue": "story_mode_call_from_rival_1",
					"rival": "rival_company_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "an_eye_for_an_eye_3",
					"id": "finish_dialogue",
					"startDialogue": "an_eye_for_an_eye_3_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "timeline.EVENTS.NEW_WEEK"
				},
				{
					"id": "wait_for_event",
					"event": "rivalGameCompany.EVENTS.SLANDER_POPUP_CLOSED",
					"overrides": {
						"playerSlanderDiscoveryChanceMult": 0,
						"allowRivalSlander": true
					}
				},
				{
					"dialogueID": "an_eye_for_an_eye_4",
					"id": "finish_dialogue",
					"startDialogue": "an_eye_for_an_eye_4_1",
					"overrides": {
						"playerSlanderDiscoveryChanceMult": 1
					}
				},
				{
					"id": "wait_for_event",
					"event": "rivalGameCompany.EVENTS.SLANDER_FOUND_OUT"
				},
				{
					"id": "wait_for_event",
					"event": "rivalGameCompany.EVENTS.SLANDER_POPUP_CLOSED"
				},
				{
					"dialogueID": "an_eye_for_an_eye_5",
					"id": "finish_dialogue",
					"startDialogue": "an_eye_for_an_eye_5_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"lockActions": [
							"reconsider_court_case"
						]
					}
				},
				{
					"id": "wait_for_event",
					"event": "hudBottom.EVENTS.SHOWING_PROPERTY_BUTTONS",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROPERTY_AND_RIVALS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROPERTY_AND_RIVALS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "rivalGameCompanies.EVENTS.OPENED_MENU",
					"overrides": {
						"expandHUD": "property_and_rivals_button",
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.RIVALS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.RIVALS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "rivalGameCompany.EVENTS.FINISHED_COURT",
					"overrides": {
						"resumeTime": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "an_eye_for_an_eye_6",
					"id": "finish_dialogue",
					"startDialogue": "an_eye_for_an_eye_6_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"unlockActions": [
							"reconsider_court_case",
							"player_slander",
							"rivalGameCompanies.INSTANT_COURT_BUTTONS",
							"buyout_rivals"
						],
						"initRivals": [
							"rival_company_2",
							"rival_company_3"
						],
						"setRivalOffices": [
							{
								"rival": "rival_company_2",
								"officeIDs": [
									"office_medium_8"
								]
							},
							{
								"rival": "rival_company_3",
								"officeIDs": [
									"office_medium_7"
								]
							}
						],
						"makeRivalBankrupt": "rival_company_1"
					}
				}
			]
		],
		"required": [
			1
		]
	},
	"tutorial_construction_1": {
		"id": "tutorial_construction_1",
		"icon": "objective_getting_started",
		"autoClaim": true,
		"name": "Construction Basics",
		"description": "Learn the basics of construction",
		"hud": 2,
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "studio.EVENTS.CONFIRM_STUDIO_NAME"
				},
				{
					"dialogueID": "tutorial_construction_1",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_construction_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "hudBottom.EVENTS.SHOWING_PROPERTY_BUTTONS",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROPERTY_AND_RIVALS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROPERTY_AND_RIVALS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.ENTER_EXPANSION_MODE",
					"overrides": {
						"expandHUD": "property_and_rivals_button",
						"disableBuildingPurchases": true,
						"stopTime": 1,
						"disableExpansion": true,
						"clickIDs": [
							"hudBottom.PROPERTY_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 90,
							"widthOffset": "-1.5",
							"elementID": "hudBottom.PROPERTY_BUTTON_ID",
							"align": "gui.SIDES.LEFT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"dialogueID": "tutorial_construction_2",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_construction_2_1"
				},
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.CONSTRUCTION_MODE_CHANGED",
					"overrides": {
						"disableBuildingPurchases": true,
						"stopTime": 1,
						"disableExpansion": true,
						"clickIDs": [
							"studio.expansion:getObjectTabID(\"office\")"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "studio.expansion:getObjectTabID(\"office\")",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.CLICKED_OBJECT_OPTION",
					"overrides": {
						"clickIDs": [
							"workplace_icon"
						],
						"arrow": {
							"heightOffset": "-0.25",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "workplace_icon",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "have_workplaces",
					"amount": 7,
					"progressTracking": {
						"class": "ObjectiveTaskHUDDisplay"
					}
				},
				{
					"dialogueID": "tutorial_construction_3",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_construction_3_1"
				},
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.CONSTRUCTION_MODE_CHANGED",
					"overrides": {
						"disableBuildingPurchases": true,
						"stopTime": 1,
						"disableExpansion": true,
						"clickIDs": [
							"studio.expansion:getObjectTabID(\"sanitary\")"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "studio.expansion:getObjectTabID(\"sanitary\")",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "have_room_types",
					"roomTypes": {
						"studio.ROOM_TYPES.TOILET": 1
					},
					"progressTracking": {
						"class": "ObjectiveTaskHUDDisplay"
					}
				},
				{
					"dialogueID": "tutorial_construction_4",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_construction_4_1"
				},
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.CONSTRUCTION_MODE_CHANGED",
					"overrides": {
						"disableBuildingPurchases": true,
						"stopTime": 1,
						"disableExpansion": true,
						"clickIDs": [
							"studio.expansion:getObjectTabID(\"food\")"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "studio.expansion:getObjectTabID(\"food\")",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.CLICKED_OBJECT_OPTION",
					"overrides": {
						"clickIDs": [
							"water_dispenser_icon"
						],
						"arrow": {
							"heightOffset": "-0.25",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "water_dispenser_icon",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"objectClass": "water_dispenser",
					"id": "have_objects",
					"amount": 1,
					"progressTracking": {
						"class": "ObjectiveTaskHUDDisplay"
					}
				},
				{
					"dialogueID": "tutorial_construction_5",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_construction_5_1"
				},
				{
					"expansions": 3,
					"id": "expand_office",
					"overrides": {
						"enableExpansion": true
					},
					"progressTracking": {
						"class": "ObjectiveTaskHUDDisplay"
					}
				},
				{
					"dialogueID": "tutorial_construction_6",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_construction_6_1"
				},
				{
					"id": "wait_for_event",
					"event": "camera.EVENTS.APPROACH_FINISHED",
					"overrides": {
						"lockUI": true,
						"moveCameraToBuilding": "office_medium_4"
					}
				},
				{
					"id": "wait_for_event",
					"event": "officeBuilding.EVENTS.PURCHASED",
					"overrides": {
						"enableBuildingPurchases": true
					},
					"progressTracking": {
						"class": "ObjectiveTaskHUDDisplay"
					}
				},
				{
					"dialogueID": "tutorial_construction_7",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_construction_7_1"
				},
				{
					"id": "wait_for_event",
					"event": "studio.expansion.EVENTS.LEAVE_EXPANSION_MODE",
					"overrides": {
						"arrow": {
							"elementID": "studio.expansion.EXIT_EXPANSION_BUTTON_ID",
							"align": "gui.SIDES.LEFT",
							"offset": [
								0,
								0
							],
							"heightOffset": "0.5",
							"angle": 270,
							"widthOffset": 2,
							"skipBackgroundFade": true
						}
					}
				}
			]
		],
		"required": [
			1
		]
	},
	"tutorial_employees_1": {
		"id": "tutorial_employees_1",
		"icon": "objective_getting_started",
		"autoClaim": true,
		"name": "Employee Basics",
		"description": "Learn the basics of employees",
		"hud": 3,
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"stopTime": 1
					}
				},
				{
					"dialogueID": "tutorial_employees_1",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_employees_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "mainHUD.EVENTS.SHOWING_EMPLOYEE_BUTTONS",
					"overrides": {
						"clickIDs": [
							"mainHUD.EMPLOYEES_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "mainHUD.EMPLOYEES_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						},
						"generateEachRole": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "employeeCirculation.EVENTS.OPENED_MENU",
					"overrides": {
						"stopTime": 1,
						"expandHUD": "mainHUD.EMPLOYEES_BUTTON_ID",
						"clickIDs": [
							"mainHUD.JOB_SEEKERS_MENU_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 90,
							"widthOffset": "-1.5",
							"elementID": "mainHUD.JOB_SEEKERS_MENU_ID",
							"align": "gui.SIDES.LEFT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "send_job_offer_task",
					"requiredRoles": [
						[
							"software_engineer",
							1
						],
						[
							"sound_engineer",
							1
						],
						[
							"artist",
							1
						],
						[
							"designer",
							1
						],
						[
							"manager",
							1
						],
						[
							"writer",
							1
						]
					]
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "tutorial_employees_2",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_employees_2_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_specific_events",
					"events": {
						"timeline.EVENTS.SPEED_CHANGED": true
					},
					"condition": "speed",
					"overrides": {
						"clickIDs": [
							"topHUD.SPEED_ONE_ID"
						],
						"arrow": {
							"heightOffset": 4,
							"angle": 0,
							"widthOffset": "0.5",
							"elementID": "topHUD.SPEED_ONE_ID",
							"align": "gui.SIDES.DOWN",
							"offset": [
								0,
								0
							]
						},
						"stopTime": 1,
						"allowTimeAdjustment": true
					}
				},
				{
					"id": "hire_employees_task",
					"requiredRoles": [
						[
							"software_engineer",
							1
						],
						[
							"sound_engineer",
							1
						],
						[
							"artist",
							1
						],
						[
							"designer",
							1
						],
						[
							"manager",
							1
						],
						[
							"writer",
							1
						]
					],
					"overrides": {
						"jobAcceptChance": 100,
						"allowTimeAdjustment": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "tutorial_employees_3",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_employees_3_1"
				},
				{
					"id": "wait_for_event",
					"event": "developer.EVENTS.COMBOBOX_FILLED"
				},
				{
					"id": "wait_for_event",
					"event": "developer.EVENTS.INFO_MENU_OPENED",
					"overrides": {
						"disableAutoClose": "developer.COMBOBOX_ID",
						"clickIDs": [
							"developer.EMPLOYEE_INFO_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 90,
							"widthOffset": 0,
							"elementID": "developer.EMPLOYEE_INFO_ID",
							"align": "gui.SIDES.LEFT",
							"offset": [
								"-25",
								0
							]
						},
						"stopTime": true,
						"suppressMainMenu": true
					}
				}
			]
		],
		"required": [
			1
		]
	},
	"tutorial_construction_employees": {
		"id": "tutorial_construction_employees",
		"icon": "objective_getting_started",
		"autoClaim": true,
		"name": "Employee Basics",
		"description": "Learn the basics of employees",
		"hud": 3,
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"stopTime": 1
					}
				},
				{
					"dialogueID": "tutorial_employees_1",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_employees_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "mainHUD.EVENTS.SHOWING_EMPLOYEE_BUTTONS",
					"overrides": {
						"clickIDs": [
							"mainHUD.EMPLOYEES_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "mainHUD.EMPLOYEES_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						},
						"generateEachRole": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "employeeCirculation.EVENTS.OPENED_MENU",
					"overrides": {
						"stopTime": 1,
						"expandHUD": "mainHUD.EMPLOYEES_BUTTON_ID",
						"clickIDs": [
							"mainHUD.JOB_SEEKERS_MENU_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 90,
							"widthOffset": "-1.5",
							"elementID": "mainHUD.JOB_SEEKERS_MENU_ID",
							"align": "gui.SIDES.LEFT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "send_job_offer_task",
					"requiredRoles": [
						[
							"software_engineer",
							1
						],
						[
							"sound_engineer",
							1
						],
						[
							"artist",
							1
						],
						[
							"designer",
							1
						],
						[
							"manager",
							1
						],
						[
							"writer",
							1
						]
					]
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "tutorial_employees_2",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_employees_2_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_specific_events",
					"events": {
						"timeline.EVENTS.SPEED_CHANGED": true
					},
					"condition": "speed",
					"overrides": {
						"clickIDs": [
							"topHUD.SPEED_ONE_ID"
						],
						"arrow": {
							"heightOffset": 4,
							"angle": 0,
							"widthOffset": "0.5",
							"elementID": "topHUD.SPEED_ONE_ID",
							"align": "gui.SIDES.DOWN",
							"offset": [
								0,
								0
							]
						},
						"stopTime": 1,
						"allowTimeAdjustment": true
					}
				},
				{
					"id": "hire_employees_task",
					"requiredRoles": [
						[
							"software_engineer",
							1
						],
						[
							"sound_engineer",
							1
						],
						[
							"artist",
							1
						],
						[
							"designer",
							1
						],
						[
							"manager",
							1
						],
						[
							"writer",
							1
						]
					],
					"overrides": {
						"jobAcceptChance": 100,
						"allowTimeAdjustment": true
					}
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"dialogueID": "tutorial_employees_3",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_employees_3_1"
				},
				{
					"id": "wait_for_event",
					"event": "developer.EVENTS.COMBOBOX_FILLED"
				},
				{
					"id": "wait_for_event",
					"event": "developer.EVENTS.INFO_MENU_OPENED",
					"overrides": {
						"disableAutoClose": "developer.COMBOBOX_ID",
						"clickIDs": [
							"developer.EMPLOYEE_INFO_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 90,
							"widthOffset": 0,
							"elementID": "developer.EMPLOYEE_INFO_ID",
							"align": "gui.SIDES.LEFT",
							"offset": [
								"-25",
								0
							]
						},
						"stopTime": true,
						"suppressMainMenu": true
					}
				}
			]
		],
		"required": [
			1
		],
		"requirements": {
			"completedObjectives": [
				"tutorial_construction_1"
			]
		}
	},
	"tutorial_projects_1": {
		"autoClaim": true,
		"id": "tutorial_projects_1",
		"icon": "objective_getting_started",
		"name": "Project Basics",
		"description": "Learn the basics of working on projects",
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"stopTime": 1
					}
				},
				{
					"dialogueID": "tutorial_projects_1",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROJECTS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROJECTS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.ENGINES_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.ENGINES"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": "-90",
							"widthOffset": "0.5",
							"elementID": "projectsMenu.ELEMENT_IDS.ENGINES",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_specific_events",
					"events": {
						"engine.EVENTS.FINISHED_ENGINE": true,
						"engineLicensing.EVENTS.PURCHASED": true
					},
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_2",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_2_1"
				},
				{
					"id": "optional_task",
					"event": "projectsMenu.EVENTS.OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROJECTS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROJECTS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "optional_task",
					"event": "projectsMenu.EVENTS.PROJECTS_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.PROJECTS"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 270,
							"widthOffset": 1,
							"elementID": "projectsMenu.ELEMENT_IDS.PROJECTS",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "optional_task",
					"event": "projectsMenu.EVENTS.NEW_GAME_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.NEW_GAME"
						],
						"arrow": {
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true,
							"elementID": "projectsMenu.ELEMENT_IDS.NEW_GAME",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.BEGAN_WORK",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_3",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_3_1"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.REACHED_RELEASE_STATE"
				},
				{
					"dialogueID": "tutorial_projects_4",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_4_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"arrow": {
							"elementID": "active_game",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "finish_game",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_5",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_5_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"arrow": {
							"elementID": "active_game",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.PRE_RELEASE_VERIFICATION",
					"overrides": {
						"clickIDs": [
							"gameProject.RELEASE_GAME_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 270,
							"widthOffset": 0,
							"followElement": true,
							"elementID": "gameProject.RELEASE_GAME_BUTTON_ID",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								30,
								0
							],
							"keepOpen": true
						},
						"suppressMainMenu": true
					}
				},
				{
					"id": "wait_for_event",
					"disableFailStateOnFinish": true,
					"event": "studio.EVENTS.RELEASED_GAME",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_6",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_6_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "projectReview.EVENTS.OPENED"
				},
				{
					"id": "wait_for_event",
					"event": "projectReview.EVENTS.CLOSED"
				},
				{
					"dialogueID": "tutorial_projects_7",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_7_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				}
			]
		],
		"required": [
			1
		]
	},
	"tutorial_construction_projects": {
		"autoClaim": true,
		"id": "tutorial_construction_projects",
		"icon": "objective_getting_started",
		"name": "Project Basics",
		"description": "Learn the basics of working on projects",
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"stopTime": 1
					}
				},
				{
					"dialogueID": "tutorial_projects_1",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROJECTS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROJECTS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.ENGINES_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.ENGINES"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": "-90",
							"widthOffset": "0.5",
							"elementID": "projectsMenu.ELEMENT_IDS.ENGINES",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_specific_events",
					"events": {
						"engine.EVENTS.FINISHED_ENGINE": true,
						"engineLicensing.EVENTS.PURCHASED": true
					},
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_2",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_2_1"
				},
				{
					"id": "optional_task",
					"event": "projectsMenu.EVENTS.OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROJECTS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROJECTS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "optional_task",
					"event": "projectsMenu.EVENTS.PROJECTS_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.PROJECTS"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 270,
							"widthOffset": 1,
							"elementID": "projectsMenu.ELEMENT_IDS.PROJECTS",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "optional_task",
					"event": "projectsMenu.EVENTS.NEW_GAME_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.NEW_GAME"
						],
						"arrow": {
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true,
							"elementID": "projectsMenu.ELEMENT_IDS.NEW_GAME",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.BEGAN_WORK",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_3",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_3_1"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.REACHED_RELEASE_STATE"
				},
				{
					"dialogueID": "tutorial_projects_4",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_4_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"arrow": {
							"elementID": "active_game",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "finish_game",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_5",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_5_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"arrow": {
							"elementID": "active_game",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.PRE_RELEASE_VERIFICATION",
					"overrides": {
						"clickIDs": [
							"gameProject.RELEASE_GAME_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 270,
							"widthOffset": 0,
							"followElement": true,
							"elementID": "gameProject.RELEASE_GAME_BUTTON_ID",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								30,
								0
							],
							"keepOpen": true
						},
						"suppressMainMenu": true
					}
				},
				{
					"id": "wait_for_event",
					"disableFailStateOnFinish": true,
					"event": "studio.EVENTS.RELEASED_GAME",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_6",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_6_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "projectReview.EVENTS.OPENED"
				},
				{
					"id": "wait_for_event",
					"event": "projectReview.EVENTS.CLOSED"
				},
				{
					"dialogueID": "tutorial_projects_7",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_7_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				}
			]
		],
		"required": [
			1
		],
		"requirements": {
			"completedObjectives": [
				"tutorial_construction_employees"
			]
		}
	},
	"tutorial_employees_projects": {
		"autoClaim": true,
		"id": "tutorial_employees_projects",
		"icon": "objective_getting_started",
		"name": "Project Basics",
		"description": "Learn the basics of working on projects",
		"tracks": [
			[
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES",
					"overrides": {
						"stopTime": 1
					}
				},
				{
					"dialogueID": "tutorial_projects_1",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_1_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROJECTS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROJECTS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "projectsMenu.EVENTS.ENGINES_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.ENGINES"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": "-90",
							"widthOffset": "0.5",
							"elementID": "projectsMenu.ELEMENT_IDS.ENGINES",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_specific_events",
					"events": {
						"engine.EVENTS.FINISHED_ENGINE": true,
						"engineLicensing.EVENTS.PURCHASED": true
					},
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_2",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_2_1"
				},
				{
					"id": "optional_task",
					"event": "projectsMenu.EVENTS.OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"hudBottom.PROJECTS_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "-1",
							"angle": 180,
							"widthOffset": "0.5",
							"elementID": "hudBottom.PROJECTS_BUTTON_ID",
							"align": "gui.SIDES.TOP",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "optional_task",
					"event": "projectsMenu.EVENTS.PROJECTS_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.PROJECTS"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 270,
							"widthOffset": 1,
							"elementID": "projectsMenu.ELEMENT_IDS.PROJECTS",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "optional_task",
					"event": "projectsMenu.EVENTS.NEW_GAME_TAB_OPENED",
					"overrides": {
						"stopTime": 1,
						"clickIDs": [
							"projectsMenu.ELEMENT_IDS.NEW_GAME"
						],
						"arrow": {
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true,
							"elementID": "projectsMenu.ELEMENT_IDS.NEW_GAME",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							]
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.BEGAN_WORK",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_3",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_3_1"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.REACHED_RELEASE_STATE"
				},
				{
					"dialogueID": "tutorial_projects_4",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_4_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"arrow": {
							"elementID": "active_game",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "finish_game",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_5",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_5_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.OPENED_INTERACTION_MENU",
					"overrides": {
						"stopTime": 1,
						"arrow": {
							"elementID": "active_game",
							"align": "gui.SIDES.BOTTOM",
							"offset": [
								0,
								0
							],
							"heightOffset": 1,
							"angle": 0,
							"widthOffset": "0.5",
							"followElement": true
						}
					}
				},
				{
					"id": "wait_for_event",
					"event": "gameProject.EVENTS.PRE_RELEASE_VERIFICATION",
					"overrides": {
						"clickIDs": [
							"gameProject.RELEASE_GAME_BUTTON_ID"
						],
						"arrow": {
							"heightOffset": "0.5",
							"angle": 270,
							"widthOffset": 0,
							"followElement": true,
							"elementID": "gameProject.RELEASE_GAME_BUTTON_ID",
							"align": "gui.SIDES.RIGHT",
							"offset": [
								30,
								0
							],
							"keepOpen": true
						},
						"suppressMainMenu": true
					}
				},
				{
					"id": "wait_for_event",
					"disableFailStateOnFinish": true,
					"event": "studio.EVENTS.RELEASED_GAME",
					"overrides": {
						"allowTimeAdjustment": true
					}
				},
				{
					"dialogueID": "tutorial_projects_6",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_6_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				},
				{
					"id": "wait_for_event",
					"event": "projectReview.EVENTS.OPENED"
				},
				{
					"id": "wait_for_event",
					"event": "projectReview.EVENTS.CLOSED"
				},
				{
					"dialogueID": "tutorial_projects_7",
					"id": "finish_dialogue",
					"startDialogue": "tutorial_projects_7_1"
				},
				{
					"id": "wait_for_event",
					"event": "frameController.EVENTS.CLEARED_FRAMES"
				}
			]
		],
		"required": [
			1
		],
		"requirements": {
			"completedObjectives": [
				"tutorial_employees_1"
			]
		}
	}
}
