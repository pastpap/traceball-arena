module Boards.Decode exposing (boardSummaryDecoder, createdBoardInfoDecoder)

import Boards.Summary exposing (BoardSummary, CreatedBoardInfo)
import Json.Decode as Decode


boardSummaryDecoder : Decode.Decoder BoardSummary
boardSummaryDecoder =
    Decode.map3
        (\summary isOwner lastActivityAt ->
            { summary | isOwner = isOwner, lastActivityAt = lastActivityAt }
        )
        (Decode.map8
            (\roomId state occupiedCount activeCount vacantCount p1Status p2Status moveCount ->
                { roomId = roomId
                , state = state
                , occupiedCount = occupiedCount
                , activeCount = activeCount
                , vacantCount = vacantCount
                , p1Status = p1Status
                , p2Status = p2Status
                , moveCount = moveCount
                , isOwner = False
                , lastActivityAt = Nothing
                }
            )
            (Decode.field "roomId" Decode.string)
            (Decode.oneOf [ Decode.field "state" Decode.string, Decode.succeed "unknown" ])
            (Decode.oneOf [ Decode.at [ "occupancy", "occupiedCount" ] Decode.int, Decode.at [ "occupancy", "activeCount" ] Decode.int, Decode.succeed 0 ])
            (Decode.oneOf [ Decode.at [ "occupancy", "activeCount" ] Decode.int, Decode.succeed 0 ])
            (Decode.oneOf [ Decode.at [ "occupancy", "vacantCount" ] Decode.int, Decode.succeed 0 ])
            (Decode.oneOf [ Decode.at [ "occupancy", "p1" ] Decode.string, Decode.succeed "vacant" ])
            (Decode.oneOf [ Decode.at [ "occupancy", "p2" ] Decode.string, Decode.succeed "vacant" ])
            (Decode.oneOf [ Decode.field "moveCount" Decode.int, Decode.succeed 0 ])
        )
        (Decode.oneOf [ Decode.field "isOwner" Decode.bool, Decode.succeed False ])
        (Decode.oneOf
            [ Decode.field "lastActivityAt" (Decode.nullable Decode.int)
            , Decode.field "updatedAt" (Decode.nullable Decode.int)
            , Decode.succeed Nothing
            ]
        )


createdBoardInfoDecoder : Decode.Decoder CreatedBoardInfo
createdBoardInfoDecoder =
    Decode.map2 CreatedBoardInfo
        (Decode.field "roomId" Decode.string)
        (Decode.field "url" Decode.string)
