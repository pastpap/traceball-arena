module Boards.Summary exposing (BoardSummary, CreatedBoardInfo)


type alias BoardSummary =
    { roomId : String
    , state : String
    , occupiedCount : Int
    , activeCount : Int
    , vacantCount : Int
    , p1Status : String
    , p2Status : String
    , moveCount : Int
    , isOwner : Bool
    , lastActivityAt : Maybe Int
    }


type alias CreatedBoardInfo =
    { roomId : String
    , url : String
    }
