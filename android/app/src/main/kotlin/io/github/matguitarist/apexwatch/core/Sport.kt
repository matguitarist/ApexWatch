package io.github.matguitarist.apexwatch.core

/** The watch's sports, grouped the way the Mac app names them. */
enum class Sport {
    OutdoorWalk, OutdoorRun, Hike, Climbing, TrailRun, Cycling, OutdoorSwim, IndoorWalk, IndoorRun, IndoorCycling, Elliptical,
    Yoga, Rowing, PoolSwim, Hiit, Strength, Stairs, Pilates, Dance, MartialArts, Soccer, Basketball, Volleyball, Badminton,
    TableTennis, Skiing, Hockey, Skating, JumpRope, Tennis, Baseball, Golf, Other;

    /** Speed is read in km/h; on foot it is a pace. */
    val isRide get() = this == Cycling || this == IndoorCycling

    companion object {
        fun of(code: Int): Sport = when (if (code >= 32_768) code - 32_768 else code) {
            1, 128 -> OutdoorWalk
            2 -> OutdoorRun
            3 -> Hike
            4, 16, 103, 153 -> Climbing
            5 -> TrailRun
            6 -> Cycling
            7 -> OutdoorSwim
            8, 112, 129 -> IndoorWalk
            9, 127 -> IndoorRun
            11 -> IndoorCycling
            12 -> Elliptical
            13 -> Yoga
            14 -> Rowing
            15 -> PoolSwim
            21 -> Hiit
            10, in 22..24, 26, 27, in 29..39, 101, in 104..106, 114, 124, in 131..133, 160 -> Strength
            25 -> Stairs
            28 -> Pilates
            in 54..58, 115, 116, 118, in 145..151, 155, 163, 164 -> Dance
            in 59..67 -> MartialArts
            53, 68 -> Soccer
            69 -> Basketball
            70, 142 -> Volleyball
            71 -> Badminton
            72 -> TableTennis
            80, 81, 156 -> Skiing
            82, 109 -> Hockey
            83, 138, 139, 168 -> Skating
            102 -> JumpRope
            107 -> Tennis
            108 -> Baseball
            117 -> Golf
            else -> Other
        }
    }
}
