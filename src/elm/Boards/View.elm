module Boards.View exposing (boardSummaryStateLabel, viewBoardCard, viewBoardListSection)

import Boards.Summary exposing (BoardSummary)
import Element exposing (..)
import Element.Border as Border
import Element.Font as Font
import Element.Input as Input
import Html.Attributes


type alias Actions msg =
    { onRefresh : msg
    , onCopy : String -> msg
    , onDelete : String -> msg
    }


viewBoardListSection : Actions msg -> List BoardSummary -> Element msg
viewBoardListSection actions boardList =
    column
        [ width fill
        , htmlAttribute (Html.Attributes.class "tb-surface")
        , Border.rounded 12
        , Border.width 1
        , padding 12
        , spacing 8
        ]
        [ row [ width fill ]
            [ el [ Font.bold, Font.size 14, Font.color (rgb255 140 200 140), htmlAttribute (Html.Attributes.class "tb-board-list-title") ] (text "Live boards")
            , el [ alignRight ]
                (Input.button
                    [ width (px 48)
                    , height (px 48)
                    , htmlAttribute (Html.Attributes.class "tb-button tb-button-secondary")
                    , Border.rounded 12
                    , Font.size 24
                    , Font.bold
                    , padding 0
                    , htmlAttribute (Html.Attributes.id "refreshBoards")
                    ]
                    { onPress = Just actions.onRefresh
                    , label = el [ centerX, centerY ] (text "↻")
                    }
                )
            ]
        , if List.isEmpty boardList then
            el [ Font.size 13, Font.color (rgba255 255 255 255 0.5), htmlAttribute (Html.Attributes.class "tb-board-list-empty") ] (text "No live boards. Create one!")

          else
            column [ width fill, spacing 6 ]
                (List.map (viewBoardCard actions) boardList)
        ]


viewBoardCard : Actions msg -> BoardSummary -> Element msg
viewBoardCard actions board =
    column
        [ width fill
        , spacing 8
        , htmlAttribute (Html.Attributes.class "tb-surface tb-board-card")
        , Border.rounded 8
        , padding 10
        , htmlAttribute (Html.Attributes.attribute "data-elm-board-card" board.roomId)
        ]
        [ row [ width fill, spacing 8 ]
            [ el [ Font.bold, Font.size 15, width fill, htmlAttribute (Html.Attributes.class "tb-board-code") ] (text board.roomId)
            , el [ Font.size 12, Font.color (rgba255 255 255 255 0.5), width shrink, htmlAttribute (Html.Attributes.class "tb-board-occupancy") ]
                (text (String.fromInt board.occupiedCount ++ "/2 seated"))
            ]
        , row [ width fill, spacing 8, htmlAttribute (Html.Attributes.class "tb-board-card-actions") ]
            [ el [ width fill, Font.size 12, htmlAttribute (Html.Attributes.class "tb-board-state") ]
                (text (boardSummaryStateLabel board.state))
            , link
                [ width (px 86)
                , height (px 44)
                , htmlAttribute (Html.Attributes.class "elm-primary-link tb-button tb-button-primary tb-board-open")
                , Border.rounded 14
                , Font.size 14
                , Font.bold
                , padding 0
                ]
                { url = "/?board=" ++ board.roomId
                , label = el [ centerX, centerY ] (text "Open")
                }
            , Input.button
                [ width (px 72)
                , height (px 44)
                , htmlAttribute (Html.Attributes.class "tb-button tb-button-secondary")
                , Border.rounded 14
                , Font.size 14
                , Font.bold
                , padding 0
                ]
                { onPress = Just (actions.onCopy board.roomId)
                , label = el [ centerX, centerY ] (text "Copy")
                }
            , if board.isOwner then
                Input.button
                    [ width (px 72)
                    , height (px 44)
                    , htmlAttribute (Html.Attributes.class "tb-button tb-button-destructive")
                    , Border.rounded 14
                    , Font.size 14
                    , Font.bold
                    , padding 0
                    ]
                    { onPress = Just (actions.onDelete board.roomId)
                    , label = el [ centerX, centerY ] (text "Delete")
                    }

              else
                none
            ]
        ]


boardSummaryStateLabel : String -> String
boardSummaryStateLabel state =
    case state of
        "WaitingForPlayers" ->
            "Waiting for players"

        "OneSeatOccupied" ->
            "1 seat occupied"

        "InProgress" ->
            "Game in progress"

        "SessionPaused" ->
            "Game paused"

        "Complete" ->
            "Round complete"

        _ ->
            state
