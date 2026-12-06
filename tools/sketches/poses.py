"""Pose data for all exercise sketches.

Single source of truth for LaufTracker/SketchCatalog.swift (see
generate_swift.py). Titles are shown in the app and therefore German.

Coordinates: x 0..100 (figure faces right), y 0..70 downwards, floor at
y = 64.

Joints:
    head, neck, hip
    mid   optional, curvature of the spine
    roll  optional, center of the foam roller
    eN/hN/kN/fN/tN  elbow/hand/knee/ankle/toes of the near side (strong)
    eF/hF/kF/fF/tF  the same for the far side (faded)

Props (optional list "props"):
    wall      wall in front (right)
    wallBack  wall behind (left)
    bench     sofa or bench behind (left)
    step      step in front (right)
"""

POSES = {
    "plank": {
        "title": "Unterarmstütz",
        "start": dict(
            head=(77, 45), neck=(70, 50), hip=(44, 56),
            eN=(70, 63), hN=(81, 63), eF=(68, 63), hF=(79, 63),
            kN=(29, 59.5), fN=(15, 62), tN=(14, 64),
            kF=(28, 60), fF=(14, 62), tF=(13, 64),
        ),
    },
    "sidePlank": {
        "title": "Seitstütz",
        "start": dict(
            head=(70, 44), neck=(64, 49), hip=(40, 56),
            eN=(64, 39), hN=(64, 29), eF=(64, 62), hF=(75, 63),
            kN=(27, 59.5), fN=(15, 62),
            kF=(27, 60.5), fF=(15, 63),
        ),
    },
    "birdDog": {
        "title": "Vierfüßlerstand",
        "start": dict(
            head=(74, 37), neck=(66, 43), hip=(40, 48),
            eN=(66, 53), hN=(66, 63), eF=(64, 53), hF=(64, 63),
            kN=(40, 62), fN=(26, 63),
            kF=(38, 62), fF=(24, 63),
        ),
        "end": dict(
            head=(74, 37), neck=(66, 43), hip=(40, 48),
            eN=(76, 40), hN=(87, 38), eF=(64, 53), hF=(64, 63),
            kN=(40, 62), fN=(26, 63),
            kF=(26, 46), fF=(12, 45),
        ),
    },
    "deadBug": {
        "title": "Dead Bug",
        "start": dict(
            head=(70, 56), neck=(62, 58), hip=(40, 58),
            eN=(63, 48), hN=(64, 38), eF=(61, 48), hF=(62, 38),
            kN=(41, 44), fN=(27, 44),
            kF=(39, 44), fF=(25, 44),
        ),
        "end": dict(
            head=(70, 56), neck=(62, 58), hip=(40, 58),
            eN=(72, 53), hN=(82, 50), eF=(61, 48), hF=(62, 38),
            kN=(41, 44), fN=(27, 44),
            kF=(27, 55), fF=(14, 53),
        ),
    },
    "bridge": {
        "title": "Beckenheben",
        "start": dict(
            head=(70, 58), neck=(63, 59), hip=(40, 59),
            eN=(53, 61), hN=(43, 62), eF=(52, 61), hF=(42, 62),
            kN=(30, 49), fN=(24, 62),
            kF=(29, 50), fF=(23, 62),
        ),
        "end": dict(
            head=(70, 58), neck=(63, 58), hip=(42, 46),
            eN=(53, 61), hN=(43, 62), eF=(52, 61), hF=(42, 62),
            kN=(28, 49), fN=(24, 62),
            kF=(27, 50), fF=(23, 62),
        ),
    },
    "sideLegRaise": {
        "title": "Seitliches Beinheben",
        "start": dict(
            head=(76, 53), neck=(68, 57), hip=(42, 58),
            eN=(62, 51), hN=(57, 60), eF=(78, 62), hF=(86, 58),
            kN=(28, 58), fN=(14, 58),
            kF=(28, 60), fF=(14, 61),
        ),
        "end": dict(
            head=(76, 53), neck=(68, 57), hip=(42, 58),
            eN=(62, 51), hN=(57, 60), eF=(78, 62), hF=(86, 58),
            kN=(29, 51), fN=(16, 44),
            kF=(28, 60), fF=(14, 61),
        ),
    },
    "singleLegStand": {
        "title": "Einbeinstand",
        "start": dict(
            head=(50, 10), neck=(50, 17), hip=(50, 37),
            eN=(56, 24), hN=(63, 26), eF=(44, 24), hF=(38, 26),
            kN=(63, 37), fN=(63, 50), tN=(68, 51),
            kF=(49, 51), fF=(48, 62), tF=(54, 64),
        ),
    },
    "lunge": {
        "title": "Ausfallschritt",
        "start": dict(
            head=(50, 10), neck=(50, 17), hip=(50, 37),
            eN=(45, 30), hN=(50, 37), eF=(45, 30), hF=(50, 37),
            kN=(51, 51), fN=(50, 62), tN=(56, 64),
            kF=(49, 51), fF=(48, 62), tF=(54, 64),
        ),
        "end": dict(
            head=(50, 20), neck=(50, 27), hip=(50, 46),
            eN=(45, 37), hN=(50, 45), eF=(45, 37), hF=(50, 45),
            kN=(64, 50), fN=(64, 62), tN=(70, 64),
            kF=(40, 59), fF=(27, 61), tF=(23, 64),
        ),
    },
    "squat": {
        "title": "Kniebeuge",
        "start": dict(
            head=(50, 10), neck=(50, 17), hip=(50, 37),
            eN=(57, 22), hN=(66, 22), eF=(55, 22), hF=(64, 22),
            kN=(51, 51), fN=(50, 62), tN=(56, 64),
            kF=(49, 51), fF=(48, 62), tF=(54, 64),
        ),
        "end": dict(
            head=(60, 21), neck=(56, 27), hip=(44, 44),
            eN=(66, 28), hN=(76, 28), eF=(64, 28), hF=(74, 28),
            kN=(59, 50), fN=(51, 62), tN=(57, 64),
            kF=(57, 51), fF=(49, 62), tF=(55, 64),
        ),
    },
    "calfRaise": {
        "title": "Wadenheben",
        "start": dict(
            head=(50, 10), neck=(50, 17), hip=(50, 37),
            eN=(52, 27), hN=(55, 36), eF=(48, 27), hF=(50, 36),
            kN=(51, 51), fN=(50, 62), tN=(56, 64),
            kF=(49, 51), fF=(48, 62), tF=(54, 64),
        ),
        "end": dict(
            head=(50, 5), neck=(50, 12), hip=(50, 32),
            eN=(52, 22), hN=(55, 31), eF=(48, 22), hF=(50, 31),
            kN=(51, 46), fN=(50, 57), tN=(57, 64),
            kF=(49, 46), fF=(48, 57), tF=(55, 64),
        ),
    },
    "hipFlexorStretch": {
        "title": "Hüftbeuger dehnen",
        "start": dict(
            head=(48, 23), neck=(48, 30), hip=(48, 49),
            eN=(55, 38), hN=(61, 46), eF=(53, 39), hF=(59, 47),
            kN=(62, 50), fN=(62, 62), tN=(68, 64),
            kF=(42, 62), fF=(28, 63),
        ),
    },
    "hamstringStretch": {
        "title": "Beinrückseite dehnen",
        "start": dict(
            head=(69, 24), neck=(63, 28), hip=(46, 39),
            eN=(64, 38), hN=(63, 47), eF=(62, 38), hF=(61, 47),
            kN=(56, 50), fN=(66, 61), tN=(68, 56),
            kF=(45, 51), fF=(44, 62), tF=(50, 64),
        ),
    },
    "quadStretch": {
        "title": "Oberschenkel vorne dehnen",
        "start": dict(
            head=(50, 10), neck=(50, 17), hip=(50, 37),
            eN=(45, 28), hN=(41, 39), eF=(56, 24), hF=(63, 26),
            kN=(50, 51), fN=(40, 42), tN=(37, 39),
            kF=(51, 51), fF=(51, 62), tF=(57, 64),
        ),
    },
    "calfStretch": {
        "title": "Wade dehnen",
        "props": ["wall"],
        "start": dict(
            head=(73, 19), neck=(69, 24), hip=(55, 40),
            eN=(77, 26), hN=(84, 22), eF=(76, 27), hF=(84, 24),
            kN=(45, 52), fN=(34, 62), tN=(40, 64),
            kF=(65, 50), fF=(66, 62), tF=(72, 64),
        ),
    },
    "childPose": {
        "title": "Kindhaltung",
        "start": dict(
            head=(66, 57), neck=(59, 54), hip=(36, 54),
            eN=(70, 61), hN=(82, 62), eF=(69, 61), hF=(81, 62),
            kN=(50, 62), fN=(34, 63),
            kF=(49, 62), fF=(33, 63),
        ),
    },
    "catCow": {
        "title": "Katze-Kuh",
        "start": dict(
            head=(74, 37), neck=(66, 43), mid=(53, 56), hip=(40, 48),
            eN=(66, 53), hN=(66, 63), eF=(64, 53), hF=(64, 63),
            kN=(40, 62), fN=(26, 63),
            kF=(38, 62), fF=(24, 63),
        ),
        "end": dict(
            head=(73, 41), neck=(66, 43), mid=(53, 36), hip=(40, 48),
            eN=(66, 53), hN=(66, 63), eF=(64, 53), hF=(64, 63),
            kN=(40, 62), fN=(26, 63),
            kF=(38, 62), fF=(24, 63),
        ),
    },
    "superman": {
        "title": "Superman",
        "start": dict(
            head=(71, 57), neck=(64, 60), hip=(40, 60),
            eN=(74, 61), hN=(84, 61), eF=(73, 61), hF=(83, 61),
            kN=(26, 61), fN=(12, 61),
            kF=(26, 62), fF=(12, 62),
        ),
        "end": dict(
            head=(71, 53), neck=(64, 57), hip=(40, 60),
            eN=(73, 52), hN=(83, 48), eF=(72, 53), hF=(82, 49),
            kN=(26, 58), fN=(13, 55),
            kF=(26, 59), fF=(13, 56),
        ),
    },
    "mountainClimber": {
        "title": "Bergsteiger",
        "start": dict(
            head=(72, 38), neck=(66, 42), hip=(42, 52),
            eN=(66, 52), hN=(66, 63), eF=(64, 52), hF=(64, 63),
            kN=(29, 57.5), fN=(16, 62), tN=(15, 64),
            kF=(28, 58), fF=(15, 62), tF=(14, 64),
        ),
        "end": dict(
            head=(72, 38), neck=(66, 42), hip=(42, 52),
            eN=(66, 52), hN=(66, 63), eF=(64, 52), hF=(64, 63),
            kN=(55, 55), fN=(45, 61), tN=(47, 64),
            kF=(28, 58), fF=(15, 62), tF=(14, 64),
        ),
    },
    "splitSquat": {
        "title": "Bulgarische Kniebeuge",
        "props": ["bench"],
        "start": dict(
            head=(49, 10), neck=(49, 17), hip=(48, 36),
            eN=(43, 26), hN=(48, 34), eF=(45, 26), hF=(49, 34),
            kN=(57, 48), fN=(60, 62), tN=(66, 64),
            kF=(38, 47), fF=(25, 49),
        ),
        "end": dict(
            head=(51, 21), neck=(50, 28), hip=(46, 47),
            eN=(44, 37), hN=(47, 45), eF=(46, 37), hF=(48, 45),
            kN=(59, 49), fN=(60, 62), tN=(66, 64),
            kF=(36, 57), fF=(25, 49),
        ),
    },
    "singleLegDeadlift": {
        "title": "Einbeiniges Kreuzheben",
        "start": dict(
            head=(50, 10), neck=(50, 17), hip=(50, 37),
            eN=(52, 27), hN=(55, 36), eF=(48, 27), hF=(50, 36),
            kN=(51, 51), fN=(50, 62), tN=(56, 64),
            kF=(47, 51), fF=(45, 62), tF=(51, 64),
        ),
        "end": dict(
            head=(75, 35), neck=(68, 36), hip=(48, 38),
            eN=(68, 46), hN=(68, 56), eF=(66, 46), hF=(66, 56),
            kN=(52, 50), fN=(52, 62), tN=(58, 64),
            kF=(34, 38), fF=(20, 37),
        ),
    },
    "stepUp": {
        "title": "Step-up",
        "props": ["step"],
        "start": dict(
            head=(46, 10), neck=(45, 17), hip=(44, 37),
            eN=(49, 27), hN=(54, 33), eF=(41, 27), hF=(40, 35),
            kN=(57, 44), fN=(60, 56), tN=(66, 58),
            kF=(44, 51), fF=(44, 62), tF=(50, 64),
        ),
        "end": dict(
            head=(66, 5), neck=(66, 12), hip=(66, 31),
            eN=(70, 21), hN=(75, 27), eF=(62, 21), hF=(60, 28),
            kN=(66, 44), fN=(66, 56), tN=(72, 58),
            kF=(78, 32), fF=(78, 45),
        ),
    },
    "tibialisRaise": {
        "title": "Schienbeinheben",
        "props": ["wallBack"],
        "start": dict(
            head=(40, 11), neck=(41, 18), hip=(46, 37),
            eN=(42, 28), hN=(44, 37), eF=(43, 28), hF=(45, 37),
            kN=(52, 50), fN=(56, 62), tN=(62, 64),
            kF=(51, 50), fF=(55, 62), tF=(61, 64),
        ),
        "end": dict(
            head=(40, 11), neck=(41, 18), hip=(46, 37),
            eN=(42, 28), hN=(44, 37), eF=(43, 28), hF=(45, 37),
            kN=(52, 50), fN=(56, 62), tN=(60, 56),
            kF=(51, 50), fF=(55, 62), tF=(59, 56),
        ),
    },
    "copenhagen": {
        "title": "Copenhagen-Seitstütz",
        "props": ["bench"],
        "start": dict(
            head=(70, 44), neck=(64, 48), hip=(40, 49),
            eN=(64, 38), hN=(64, 28), eF=(64, 61), hF=(75, 62),
            kN=(28, 49), fN=(16, 49),
            kF=(30, 58), fF=(22, 62),
        ),
    },
    "singleLegBridge": {
        "title": "Einbeiniges Beckenheben",
        "start": dict(
            head=(70, 58), neck=(63, 59), hip=(40, 59),
            eN=(53, 61), hN=(43, 62), eF=(52, 61), hF=(42, 62),
            kN=(28, 53), fN=(16, 47),
            kF=(29, 50), fF=(23, 62),
        ),
        "end": dict(
            head=(70, 58), neck=(63, 58), hip=(42, 46),
            eN=(53, 61), hN=(43, 62), eF=(52, 61), hF=(42, 62),
            kN=(30, 39), fN=(18, 32),
            kF=(28, 49), fF=(24, 62),
        ),
    },
    "rollerBridgeCurl": {
        "title": "Beinbeuger-Brücke auf der Rolle",
        "start": dict(
            head=(70, 58), neck=(63, 59), hip=(40, 59), roll=(18, 59.5),
            eN=(53, 61), hN=(43, 62), eF=(52, 61), hF=(42, 62),
            kN=(28, 57), fN=(18, 55),
            kF=(28, 57.5), fF=(17, 55.5),
        ),
        "end": dict(
            head=(70, 58), neck=(63, 58), hip=(45, 48), roll=(30, 59.5),
            eN=(53, 61), hN=(43, 62), eF=(52, 61), hF=(42, 62),
            kN=(35, 41), fN=(30, 55),
            kF=(34, 42), fF=(29, 55),
        ),
    },
    "rollCalf": {
        "title": "Waden ausrollen",
        "start": dict(
            head=(66, 31), neck=(62, 37), hip=(52, 56), roll=(28, 59.5),
            eN=(66, 49), hN=(70, 62), eF=(64, 49), hF=(68, 62),
            kN=(40, 55.5), fN=(26, 55),
            kF=(40, 56), fF=(26, 55.5),
        ),
        "end": dict(
            head=(66, 31), neck=(62, 37), hip=(52, 56), roll=(38, 59.5),
            eN=(66, 49), hN=(70, 62), eF=(64, 49), hF=(68, 62),
            kN=(40, 55.5), fN=(26, 55),
            kF=(40, 56), fF=(26, 55.5),
        ),
    },
    "rollQuad": {
        "title": "Oberschenkel vorne ausrollen",
        "start": dict(
            head=(75, 46), neck=(68, 50), hip=(48, 54), roll=(42, 59.5),
            eN=(70, 62), hN=(80, 62), eF=(68, 62), hF=(78, 62),
            kN=(34, 55.5), fN=(20, 57),
            kF=(34, 56), fF=(20, 57.5),
        ),
        "end": dict(
            head=(75, 46), neck=(68, 50), hip=(48, 54), roll=(32, 59.5),
            eN=(70, 62), hN=(80, 62), eF=(68, 62), hF=(78, 62),
            kN=(34, 55.5), fN=(20, 57),
            kF=(34, 56), fF=(20, 57.5),
        ),
    },
    "rollGlute": {
        "title": "Gesäß ausrollen",
        "start": dict(
            head=(40, 29), neck=(41, 36), hip=(46, 54), roll=(46, 59.5),
            eN=(36, 47), hN=(33, 62), eF=(38, 47), hF=(35, 62),
            kN=(58, 41), fN=(55, 46),
            kF=(58, 46), fF=(62, 62), tF=(68, 64),
        ),
    },
    "rollUpperBack": {
        "title": "Oberen Rücken ausrollen",
        "start": dict(
            head=(68, 49), neck=(62, 53), hip=(40, 57), roll=(56, 59.5),
            eN=(65, 43), hN=(70, 47), eF=(63, 43), hF=(68, 47),
            kN=(28, 46), fN=(23, 62), tN=(17, 64),
            kF=(27, 46.5), fF=(22, 62),
        ),
        "end": dict(
            head=(64, 47), neck=(58, 51), hip=(36, 55), roll=(48, 59.5),
            eN=(61, 41), hN=(66, 45), eF=(59, 41), hF=(64, 45),
            kN=(26, 44), fN=(23, 62), tN=(17, 64),
            kF=(25, 44.5), fF=(22, 62),
        ),
    },
}
