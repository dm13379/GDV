extends RefCounted

const DATA := {
	"tutorial_construction": {
		"id": "tutorial_construction",
		"display": "Tutorial - Construction",
		"description": "The go-to gametype for new players; get acquainted with the office construction mode of the game.",
		"playerCharacterStartAge": 20,
		"playerCharacterFinishAge": 60,
		"playerCharacterLearnSpeedMultiplier": 3,
		"startMoney": 2000000,
		"usersPerYear": 125000,
		"startingGenres": [
			"action",
			"adventure",
			"strategy"
		],
		"startingThemes": [
			"scifi",
			"fantasy"
		],
		"orderWeight": 0,
		"map": "tutorial",
		"rivals": [],
		"rivalBuildings": {
			"rival_company_1": "office_medium_6",
			"rival_company_3": "office_medium_8",
			"rival_company_2": "office_medium_7"
		},
		"objectiveList": [
			"tutorial_construction_1",
			"tutorial_construction_employees",
			"tutorial_construction_projects"
		],
		"startTime": 80,
		"restrictActions": [
			"scrap_game",
			"advertise_game",
			"game_conventions",
			"look_for_publisher",
			"contract_work",
			"trends"
		],
		"allowPlatformAdvertisement": false,
		"allowTrends": false,
		"campaignFinishedText": "Congratulations you've finished the Tutorial! With an understanding of the basics in mind, your next suggested step is to try the Introduction scenario!",
		"startingGeneratedEngines": 6,
		"startingHUDVisibility": 1
	},
	"tutorial_employees": {
		"id": "tutorial_employees",
		"display": "Tutorial - Employees",
		"description": "A part of the main 'Construction' tutorial, which starts after construction is explained, and the game moves on to explain the basics of employees.",
		"playerCharacterStartAge": 20,
		"playerCharacterFinishAge": 60,
		"playerCharacterLearnSpeedMultiplier": 3,
		"startMoney": 1000000,
		"usersPerYear": 125000,
		"startingGenres": [
			"action",
			"adventure",
			"strategy"
		],
		"startingThemes": [
			"scifi",
			"fantasy"
		],
		"orderWeight": 0.1,
		"map": "tutorial",
		"rivals": [],
		"rivalBuildings": {
			"rival_company_1": "office_medium_6",
			"rival_company_3": "office_medium_8",
			"rival_company_2": "office_medium_7"
		},
		"objectiveList": [
			"tutorial_employees_1",
			"tutorial_employees_projects"
		],
		"startTime": 80,
		"restrictActions": [
			"scrap_game",
			"advertise_game",
			"game_conventions",
			"look_for_publisher",
			"contract_work",
			"trends"
		],
		"allowPlatformAdvertisement": false,
		"allowTrends": false,
		"campaignFinishedText": "Congratulations you've finished the Tutorial! With an understanding of the basics in mind, your next suggested step is to try the Introduction scenario!",
		"startingGeneratedEngines": 6,
		"startingHUDVisibility": 2,
		"objects": [
			{
				"pos": [
					34,
					42
				],
				"rotation": "UP",
				"class": "workplace"
			},
			{
				"pos": [
					36,
					42
				],
				"rotation": "UP",
				"class": "workplace"
			},
			{
				"pos": [
					38,
					42
				],
				"rotation": "UP",
				"class": "workplace"
			},
			{
				"pos": [
					40,
					42
				],
				"rotation": "UP",
				"class": "workplace"
			},
			{
				"pos": [
					36,
					49
				],
				"rotation": "DOWN",
				"class": "workplace"
			},
			{
				"pos": [
					38,
					49
				],
				"rotation": "DOWN",
				"class": "workplace"
			},
			{
				"pos": [
					40,
					49
				],
				"rotation": "DOWN",
				"class": "workplace"
			},
			{
				"pos": [
					35,
					45
				],
				"rotation": "UP",
				"class": "light_source"
			},
			{
				"pos": [
					40,
					45
				],
				"rotation": "UP",
				"class": "light_source"
			},
			{
				"pos": [
					38,
					48
				],
				"rotation": "UP",
				"class": "light_source"
			},
			{
				"pos": [
					35,
					50
				],
				"rotation": "DOWN",
				"class": "water_dispenser"
			},
			{
				"pos": [
					43,
					50
				],
				"rotation": "DOWN",
				"class": "toilet"
			},
			{
				"pos": [
					42,
					50
				],
				"rotation": "DOWN",
				"class": "sink"
			},
			{
				"pos": [
					43,
					49
				],
				"rotation": "RIGHT",
				"class": "toilet_paper"
			},
			{
				"pos": [
					42,
					49
				],
				"rotation": "UP",
				"class": "light_source"
			}
		]
	},
	"tutorial_projects": {
		"id": "tutorial_projects",
		"display": "Tutorial - Projects",
		"description": "A part of the main 'Construction' tutorial, which starts after employees have been explained, and the game moves on to explain the basics of engines and game projects.",
		"playerCharacterStartAge": 20,
		"playerCharacterFinishAge": 60,
		"playerCharacterLearnSpeedMultiplier": 3,
		"startMoney": 2000000,
		"usersPerYear": 125000,
		"startingGenres": [
			"action",
			"adventure",
			"strategy"
		],
		"startingThemes": [
			"scifi",
			"fantasy"
		],
		"orderWeight": 0.2,
		"map": "tutorial",
		"rivals": [],
		"rivalBuildings": {
			"rival_company_1": "office_medium_6",
			"rival_company_3": "office_medium_8",
			"rival_company_2": "office_medium_7"
		},
		"objectiveList": [
			"tutorial_projects_1"
		],
		"startTime": 80,
		"restrictActions": [
			"scrap_game",
			"advertise_game",
			"game_conventions",
			"look_for_publisher",
			"contract_work",
			"trends"
		],
		"allowPlatformAdvertisement": false,
		"allowTrends": false,
		"campaignFinishedText": "Congratulations you've finished the Tutorial! With an understanding of the basics in mind, your next suggested step is to try the Introduction scenario!",
		"startingGeneratedEngines": 6,
		"startingHUDVisibility": 3,
		"objects": [
			{
				"pos": [
					34,
					42
				],
				"rotation": "UP",
				"class": "workplace"
			},
			{
				"pos": [
					36,
					42
				],
				"rotation": "UP",
				"class": "workplace"
			},
			{
				"pos": [
					38,
					42
				],
				"rotation": "UP",
				"class": "workplace"
			},
			{
				"pos": [
					40,
					42
				],
				"rotation": "UP",
				"class": "workplace"
			},
			{
				"pos": [
					36,
					49
				],
				"rotation": "DOWN",
				"class": "workplace"
			},
			{
				"pos": [
					38,
					49
				],
				"rotation": "DOWN",
				"class": "workplace"
			},
			{
				"pos": [
					40,
					49
				],
				"rotation": "DOWN",
				"class": "workplace"
			},
			{
				"pos": [
					35,
					45
				],
				"rotation": "UP",
				"class": "light_source"
			},
			{
				"pos": [
					40,
					45
				],
				"rotation": "UP",
				"class": "light_source"
			},
			{
				"pos": [
					38,
					48
				],
				"rotation": "UP",
				"class": "light_source"
			},
			{
				"pos": [
					35,
					50
				],
				"rotation": "DOWN",
				"class": "water_dispenser"
			},
			{
				"pos": [
					43,
					50
				],
				"rotation": "DOWN",
				"class": "toilet"
			},
			{
				"pos": [
					42,
					50
				],
				"rotation": "DOWN",
				"class": "sink"
			},
			{
				"pos": [
					43,
					49
				],
				"rotation": "RIGHT",
				"class": "toilet_paper"
			},
			{
				"pos": [
					42,
					49
				],
				"rotation": "UP",
				"class": "light_source"
			}
		],
		"startingEmployees": [
			{
				"role": "software_engineer",
				"level": [
					3,
					5
				],
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						4
					]
				}
			},
			{
				"role": "software_engineer",
				"level": [
					3,
					5
				],
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						4
					]
				}
			},
			{
				"role": "designer",
				"level": [
					3,
					5
				],
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						4
					]
				}
			},
			{
				"role": "manager",
				"level": [
					3,
					5
				],
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						4
					]
				}
			},
			{
				"role": "sound_engineer",
				"level": [
					3,
					5
				],
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						4
					]
				}
			},
			{
				"role": "artist",
				"level": [
					3,
					5
				],
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						4
					]
				}
			}
		]
	},
	"story_mode": {
		"id": "story_mode",
		"display": "Introduction",
		"description": "The go-to gametype for new players after completing the tutorial.\n\nStart out with $100,000 in a tiny office with your own player character that learns everything 3 times as fast, and slowly make your way to the top.\n\nYou will need to follow the Investor's instructions with some of the tasks being on a time limit.",
		"playerCharacterStartAge": 20,
		"playerCharacterFinishAge": 60,
		"playerCharacterLearnSpeedMultiplier": 3,
		"startMoney": 100000,
		"usersPerYear": 125000,
		"startingGenres": [
			"action",
			"adventure",
			"strategy"
		],
		"startingThemes": [
			"scifi",
			"fantasy"
		],
		"orderWeight": 1,
		"map": "story_mode",
		"rivals": [
			"rival_company_1"
		],
		"rivalBuildings": {
			"rival_company_1": "office_medium_6",
			"rival_company_3": "office_medium_8",
			"rival_company_2": "office_medium_7"
		},
		"objectiveList": [
			"getting_started",
			"vroom_vroom",
			"the_journey",
			"on_my_own",
			"climbing_the_ladder",
			"a_formidable_reputation",
			"first_contact_1",
			"an_eye_for_an_eye"
		],
		"startTime": 80.001,
		"restrictActions": [
			"contract_work",
			"engine_licensing",
			"interviews",
			"game_convention",
			"generic_project_interaction",
			"generic_game_interaction",
			"rival_game_companies",
			"story_mode_1",
			"player_steal_employees",
			"player_slander",
			"buyout_rivals"
		],
		"campaignFinishedText": "Congratulations, you've finished the Story Mode! You can keep playing onwards, or start one of the Scenarios to try your hand in a different starting setting and be faced with completely different challenges!"
	},
	"scenario_back_in_the_game": {
		"id": "scenario_back_in_the_game",
		"name": "Back in the Game",
		"display": "Scenario - Back in the Game",
		"description": "You've been chosen as a CEO replacement for a company that has lost its' former reputation. You must hire a total of 60 or more employees and acquire a total of 60,000 reputation points within 20 years.\n\nThere will be 3 other rivals.",
		"objectiveList": [
			"back_in_the_game",
			"back_in_the_game_finish"
		],
		"startMoney": 750000,
		"orderWeight": 10,
		"startTime": {
			"year": 1993,
			"month": 5
		},
		"playerCharacterLearnSpeedMultiplier": 3,
		"startingSkillLevel": 30,
		"startingGenres": [
			"rpg",
			"simulation",
			"strategy"
		],
		"startingThemes": [
			"scifi",
			"military"
		],
		"map": "back_in_the_game",
		"unlockTechAtStartTime": true,
		"rivals": [
			"back_in_the_game_1",
			"back_in_the_game_2",
			"back_in_the_game_3"
		],
		"rivalBuildings": {
			"back_in_the_game_1": [
				"back_in_the_game_office_3",
				"office_medium_7"
			],
			"back_in_the_game_2": "back_in_the_game_office_2",
			"back_in_the_game_3": "back_in_the_game_office_4"
		},
		"startingEmployees": [
			{
				"role": "software_engineer",
				"repeatFor": 2,
				"level": [
					3,
					5
				],
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "software_engineer",
				"level": 6,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "designer",
				"level": 4,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "manager",
				"level": 4,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "sound_engineer",
				"level": 5,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "artist",
				"level": 4,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			}
		],
		"targetReputation": 60000,
		"employeeCount": 60,
		"yearLimit": 4800,
		"startingUserCount": 2000000,
		"startingReputation": 5000,
		"campaignFinishedText": "Congratulations, you've finished the 'SCENARIO' scenario! From this point onwards it's pure freeplay, so play for as long as you'd like or start another scenario to try your hand at another challenge!",
		"startingGeneratedEngines": 6,
		"startingEngineName": "inTech 1.0"
	},
	"scenario_pay_denbts": {
		"id": "scenario_pay_denbts",
		"name": "Pay Debts",
		"display": "Scenario - Pay Debts",
		"description": "As the CEO replacement of a company that's knee-deep in debt, your objective is to pay off a debt of $50,000,000 within 20 years.\n\nThere will be 3 other rivals.",
		"objectiveList": [
			"pay_denbts"
		],
		"startMoney": 800000,
		"orderWeight": 20,
		"startTime": {
			"year": 1995,
			"month": 5
		},
		"playerCharacterLearnSpeedMultiplier": 3,
		"startingSkillLevel": 30,
		"startingGenres": [
			"fighting",
			"horror",
			"strategy"
		],
		"startingThemes": [
			"bizarre",
			"urban"
		],
		"map": "pay_denbts",
		"unlockTechAtStartTime": true,
		"rivals": [
			"pay_denbts_1",
			"pay_denbts_2",
			"pay_denbts_3"
		],
		"rivalBuildings": {
			"pay_denbts_1": [
				"pay_denbts_office_2",
				"pay_denbts_office_5"
			],
			"pay_denbts_3": "pay_denbts_office_4",
			"pay_denbts_2": "pay_denbts_office_3"
		},
		"startingEmployees": [
			{
				"role": "software_engineer",
				"repeatFor": 2,
				"level": [
					3,
					5
				],
				"hireTime": {
					"year": [
						1991,
						1993
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "software_engineer",
				"level": 6,
				"hireTime": {
					"year": [
						1991,
						1993
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "designer",
				"level": 4,
				"hireTime": {
					"year": [
						1991,
						1993
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "manager",
				"level": 4,
				"hireTime": {
					"year": [
						1991,
						1993
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "sound_engineer",
				"level": 5,
				"hireTime": {
					"year": [
						1991,
						1993
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "artist",
				"level": 4,
				"hireTime": {
					"year": [
						1991,
						1993
					],
					"month": [
						1,
						12
					]
				}
			}
		],
		"targetReputation": 60000,
		"employeeCount": 60,
		"yearLimit": 4800,
		"startingUserCount": 2000000,
		"startingReputation": 5000,
		"campaignFinishedText": "Congratulations, you've finished the 'SCENARIO' scenario! From this point onwards it's pure freeplay, so play for as long as you'd like or start another scenario to try your hand at another challenge!",
		"startingGeneratedEngines": 6,
		"startingEngineName": "ABC Engine 1.0",
		"moneyToPayOff": 50000000
	},
	"scenario_ravioli_and_pepperoni": {
		"id": "scenario_ravioli_and_pepperoni",
		"name": "Ravioli & Pepperoni",
		"display": "Scenario - Ravioli & Pepperoni",
		"description": "Having been a subsidiary of \"Arts of Electrics\" for years, your studio has been disbanded, and you have been fired after the latest game you were in charge of failed to meet the financial expectations of the publisher. You've decided to start your own company, starting out in a small office with $350,000 in bank.\n\nYour objective is to take revenge on the game developer giant that is \"Art of Electrics\" and make sure they go under.",
		"objectiveList": [
			"ravioli_and_pepperoni",
			"ravioli_and_pepperoni_finish"
		],
		"startMoney": 350000,
		"orderWeight": 25,
		"startTime": {
			"year": 1995,
			"month": 5
		},
		"playerCharacterLearnSpeedMultiplier": 3,
		"startingSkillLevel": 40,
		"startingGenres": [
			"fighting",
			"horror",
			"strategy"
		],
		"startingThemes": [
			"bizarre",
			"urban"
		],
		"map": "ravioli_and_pepperoni",
		"unlockTechAtStartTime": true,
		"rivals": [
			"ravioli_and_pepperoni_1"
		],
		"rivalBuildings": {
			"ravioli_and_pepperoni_1": [
				"ravioli_and_pepperoni_1",
				"ravioli_and_pepperoni_2"
			]
		},
		"startingEmployees": [],
		"targetReputation": 60000,
		"employeeCount": 60,
		"yearLimit": 4800,
		"startingUserCount": 2000000,
		"startingReputation": 2500,
		"campaignFinishedText": "Congratulations, you've finished the 'SCENARIO' scenario! From this point onwards it's pure freeplay, so play for as long as you'd like or start another scenario to try your hand at another challenge!",
		"startingGeneratedEngines": 6,
		"startingEngineName": false,
		"moneyToPayOff": 50000000,
		"targetRival": "ravioli_and_pepperoni_1"
	},
	"scenario_console_domination": {
		"id": "scenario_console_domination",
		"name": "Console Domination",
		"display": "Scenario - Console Domination",
		"description": "Having been chosen as the CEO of a new company that is taking interest in console hardware manufacturing, your task is to make $200,000,000 within 30 years.\n\nThis scenario acts as an introduction to console creation (with a challenge), and is recommended to play through if you're unsure of how it works.",
		"objectiveList": [
			"console_domination_1",
			"console_domination_2"
		],
		"startMoney": 10000000,
		"orderWeight": 40,
		"startTime": {
			"year": 1989,
			"month": 3
		},
		"playerCharacterLearnSpeedMultiplier": 3,
		"startingSkillLevel": 30,
		"startingGenres": [
			"action",
			"simulation",
			"strategy"
		],
		"startingThemes": [
			"scifi",
			"military"
		],
		"map": "console_domination",
		"unlockTechAtStartTime": true,
		"rivals": [
			"console_domination_1",
			"console_domination_2",
			"console_domination_3"
		],
		"rivalBuildings": {},
		"startingEmployees": [
			{
				"role": "software_engineer",
				"level": 6,
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "designer",
				"level": 4,
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "manager",
				"level": 4,
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "sound_engineer",
				"level": 5,
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "artist",
				"level": 4,
				"hireTime": {
					"year": [
						1988,
						1988
					],
					"month": [
						1,
						12
					]
				}
			}
		],
		"targetReputation": 60000,
		"employeeCount": 60,
		"yearLimit": 4800,
		"startingUserCount": 600000,
		"startingReputation": 10000,
		"campaignFinishedText": "Congratulations, you've finished the 'SCENARIO' scenario! From this point onwards it's pure freeplay, so play for as long as you'd like or start another scenario to try your hand at another challenge!",
		"startingGeneratedEngines": 6,
		"startingEngineName": false,
		"fundsToFinish": 200000000,
		"timeLimit": 7200,
		"restrictActions": [
			"cancel_platform",
			"look_for_developers",
			"discontinue_platform"
		]
	},
	"scenario_developer_commentary": {
		"id": "scenario_developer_commentary",
		"name": "Developer Commentary",
		"display": "Developer Commentary",
		"description": "Welcome to the Game Dev Studio Developer Commentary! In this scenario I will tell you how and why the game was made, what iterations certain features went through. If you're a game developer or are a fan of the game and want to find out more about how it was made - look no further.\n\nBits of commentary will get unlocked as you play through the campaign and interact with the various systems.\nCommentary that you have yet to see can be checked in the Objectives window at any time.",
		"objectiveList": [
			"scenario_developer_commentary",
			"scenario_developer_commentary_outro"
		],
		"startMoney": 5000000,
		"orderWeight": 100,
		"startTime": {
			"year": 2001,
			"month": 5
		},
		"playerCharacterLearnSpeedMultiplier": 3,
		"startingSkillLevel": 30,
		"startingGenres": [
			"rpg",
			"simulation",
			"strategy"
		],
		"startingThemes": [
			"scifi",
			"military"
		],
		"map": "back_in_the_game",
		"unlockTechAtStartTime": true,
		"rivals": [
			"back_in_the_game_1",
			"back_in_the_game_2",
			"back_in_the_game_3"
		],
		"rivalBuildings": {
			"back_in_the_game_1": [
				"back_in_the_game_office_3",
				"office_medium_7"
			],
			"back_in_the_game_2": "back_in_the_game_office_2",
			"back_in_the_game_3": "back_in_the_game_office_4"
		},
		"startingEmployees": [
			{
				"role": "software_engineer",
				"repeatFor": 2,
				"level": [
					3,
					5
				],
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "software_engineer",
				"level": 6,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "designer",
				"level": 4,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "manager",
				"level": 4,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "sound_engineer",
				"level": 5,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			},
			{
				"role": "artist",
				"level": 4,
				"hireTime": {
					"year": [
						1988,
						1992
					],
					"month": [
						1,
						12
					]
				}
			}
		],
		"targetReputation": 60000,
		"startingUserCount": 2000000,
		"startingReputation": 5000,
		"campaignFinishedText": "Congratulations, you've finished the Developer Commentary! I hope it was interesting and fun to find out how the game was made, as it was certainly fun for me to make it.",
		"startingGeneratedEngines": 6,
		"startingEngineName": "inTech 1.0"
	},
	"freeplay": {
		"id": "freeplay",
		"display": "Freeplay",
		"description": "Start out in the same circumstances on the selected map, but without any objective.\n\nWhen your player character retires you will be shown a recap of what you've achieved in those 40 game-time years, with the ability to keep playing after that point.\n\nEnjoy freeplay with no hand-holding, supervision and set objective!",
		"playerCharacterStartAge": 20,
		"playerCharacterFinishAge": 60,
		"playerCharacterLearnSpeedMultiplier": 3,
		"usersPerYear": 200000,
		"startingGenres": [
			"action",
			"adventure",
			"strategy"
		],
		"startingThemes": [
			"scifi",
			"fantasy"
		],
		"orderWeight": 200,
		"map": "story_mode",
		"rivals": [
			"rival_company_1",
			"rival_company_2",
			"rival_company_3"
		],
		"unlockTechAtStartTime": true,
		"startingGeneratedEngines": 2,
		"extraEnginesPerYear": 0.2,
		"maxEngines": 10,
		"rivalBuildings": {
			"rival_company_1": "office_medium_6",
			"rival_company_3": "office_medium_8",
			"rival_company_2": "office_medium_7"
		},
		"mapConfigs": [
			{
				"startMoney": 400000,
				"file": "story_mode",
				"name": "Introduction",
				"rivals": [
					"rival_company_1",
					"rival_company_2",
					"rival_company_3"
				],
				"rivalBuildings": {
					"rival_company_1": "office_medium_6",
					"rival_company_3": "office_medium_8",
					"rival_company_2": "office_medium_7"
				}
			},
			{
				"startMoney": 400000,
				"file": "back_in_the_game",
				"name": "Back in the Game",
				"rivals": [
					"back_in_the_game_1",
					"back_in_the_game_2",
					"back_in_the_game_3"
				],
				"rivalBuildings": {
					"back_in_the_game_1": [
						"back_in_the_game_office_3",
						"office_medium_7"
					],
					"back_in_the_game_2": "back_in_the_game_office_2",
					"back_in_the_game_3": "back_in_the_game_office_4"
				},
				"startingEmployees": [
					{
						"role": "software_engineer",
						"repeatFor": 2,
						"level": [
							3,
							5
						]
					},
					{
						"role": "software_engineer",
						"level": 6
					},
					{
						"role": "designer",
						"level": 4
					},
					{
						"role": "manager",
						"level": 4
					},
					{
						"role": "sound_engineer",
						"level": 5
					},
					{
						"role": "artist",
						"level": 4
					}
				]
			},
			{
				"startMoney": 500000,
				"file": "pay_denbts",
				"name": "Pay Debts",
				"rivals": [
					"pay_denbts_1",
					"pay_denbts_2",
					"pay_denbts_3"
				],
				"rivalBuildings": {
					"pay_denbts_1": [
						"pay_denbts_office_2",
						"pay_denbts_office_5"
					],
					"pay_denbts_3": "pay_denbts_office_4",
					"pay_denbts_2": "pay_denbts_office_3"
				},
				"startingEmployees": [
					{
						"role": "software_engineer",
						"repeatFor": 2,
						"level": [
							3,
							5
						]
					},
					{
						"role": "software_engineer",
						"level": 6
					},
					{
						"role": "designer",
						"level": 4
					},
					{
						"role": "manager",
						"level": 4
					},
					{
						"role": "sound_engineer",
						"level": 5
					},
					{
						"role": "artist",
						"level": 4
					}
				]
			},
			{
				"startMoney": 200000,
				"file": "ravioli_and_pepperoni",
				"name": "Ravioli and Pepperoni",
				"rivals": [
					"ravioli_and_pepperoni_1"
				],
				"rivalBuildings": {
					"ravioli_and_pepperoni_1": [
						"ravioli_and_pepperoni_1",
						"ravioli_and_pepperoni_2"
					]
				}
			},
			{
				"startMoney": 1000000,
				"file": "console_domination",
				"name": "Console Domination",
				"rivals": [
					"console_domination_1",
					"console_domination_2",
					"console_domination_3"
				],
				"startingEmployees": [
					{
						"role": "software_engineer",
						"level": 6
					},
					{
						"role": "designer",
						"level": 4
					},
					{
						"role": "manager",
						"level": 4
					},
					{
						"role": "sound_engineer",
						"level": 5
					},
					{
						"role": "artist",
						"level": 4
					}
				]
			}
		],
		"startingYears": [
			1988,
			1995,
			2000,
			2005,
			2010
		],
		"startFundMultipliers": [
			0.25,
			0.5,
			0.75,
			1.0,
			1.1,
			1.2
		]
	}
}
