module Boards.View exposing (BoardListState, boardSummaryStateLabel, viewBoardCard, viewBoardListSection)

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
    , pendingCopyRoom : Maybe String
    , pendingDeleteRoom : Maybe String
    , nowMs : Int
    }


type alias BoardListState =
    { loading : Bool
    , connectionStatus : String
    , error : Maybe String
    }


type VisualState
    = WaitingVisual
    | ActiveVisual
    | PausedVisual
    | CompleteVisual
    | ReservedVisual
    | UnavailableVisual


viewBoardListSection : Actions msg -> BoardListState -> List BoardSummary -> Element msg
viewBoardListSection actions listState boardList =
    let
        hasRows =
            not (List.isEmpty boardList)
    in
    column
        [ width fill
        , htmlAttribute (Html.Attributes.class "tb-surface tb-board-list tb-motion-region")
        , htmlAttribute (Html.Attributes.attribute "data-motion-surface" "board-list")
        , Border.rounded 12
        , Border.width 1
        , padding 12
        , spacing 8
        ]
        [ row [ width fill, htmlAttribute (Html.Attributes.class "tb-board-list-header") ]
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
                    , htmlAttribute (Html.Attributes.attribute "aria-label" "Refresh live boards")
                    ]
                    { onPress = Just actions.onRefresh
                    , label = el [ centerX, centerY ] (text "↻")
                    }
                )
            ]
        , case boardListBanner listState hasRows of
            Just ( className, message ) ->
                el
                    [ Font.size 13
                    , htmlAttribute (Html.Attributes.class className)
                    , htmlAttribute (Html.Attributes.attribute "role" "status")
                    , htmlAttribute (Html.Attributes.attribute "aria-live" "polite")
                    , htmlAttribute (Html.Attributes.attribute "aria-atomic" "true")
                    ]
                    (text message)

            Nothing ->
                none
        , if hasRows then
            column [ width fill, spacing 8 ]
                (List.map (viewBoardCard actions) boardList)

          else
            none
        ]


boardListBanner : BoardListState -> Bool -> Maybe ( String, String )
boardListBanner listState hasRows =
    if listState.loading && not hasRows then
        Just ( "tb-board-list-empty tb-board-list-loading", "Loading live boards…" )

    else if listState.error /= Nothing && not hasRows then
        Just ( "tb-board-list-empty tb-board-list-error", "Could not read live boards right now." )

    else
        case listState.connectionStatus of
            "disconnected" ->
                if hasRows then
                    Just ( "tb-board-list-empty tb-board-list-stale", "Offline — showing the last loaded boards." )

                else
                    Just ( "tb-board-list-empty tb-board-list-offline", "Offline. Live boards are unavailable." )

            "error" ->
                if hasRows then
                    Just ( "tb-board-list-empty tb-board-list-stale", "Connection issue — showing the last loaded boards." )

                else
                    Just ( "tb-board-list-empty tb-board-list-error", "Connection failed. Live boards are unavailable." )

            "connecting" ->
                if hasRows then
                    Just ( "tb-board-list-empty tb-board-list-stale", "Refreshing board statuses…" )

                else
                    Nothing

            _ ->
                if hasRows then
                    Nothing

                else
                    Just ( "tb-board-list-empty", "No live boards yet. Create one!" )


viewBoardCard : Actions msg -> BoardSummary -> Element msg
viewBoardCard actions board =
    let
        copyPending =
            actions.pendingCopyRoom == Just board.roomId

        deletePending =
            actions.pendingDeleteRoom == Just board.roomId

        actionLocked =
            copyPending || deletePending || actions.pendingCopyRoom /= Nothing || actions.pendingDeleteRoom /= Nothing

        badges =
            stateBadges board
    in
    column
        [ width fill
        , spacing 10
        , htmlAttribute (Html.Attributes.class "tb-surface tb-board-card tb-board-card-reveal")
        , Border.rounded 8
        , padding 10
        , htmlAttribute (Html.Attributes.attribute "data-elm-board-card" board.roomId)
        , htmlAttribute (Html.Attributes.attribute "data-motion-state" "confirmed")
        , htmlAttribute (Html.Attributes.attribute "data-board-state" board.state)
        ]
        [ link
            [ width fill
            , htmlAttribute (Html.Attributes.class "tb-board-open-surface")
            , Border.rounded 10
            , padding 10
            ]
            { url = "/?board=" ++ board.roomId
            , label =
                column [ width fill, spacing 8 ]
                    [ row [ width fill, spacing 8 ]
                        [ el [ Font.bold, Font.size 15, width fill, htmlAttribute (Html.Attributes.class "tb-board-code") ] (text board.roomId)
                        , if board.isOwner then
                            el [ Font.size 11, htmlAttribute (Html.Attributes.class "tb-board-owner") ] (text "Owned by you")

                          else
                            none
                        ]
                    , row [ width fill, spacing 8 ]
                        [ el [ Font.size 12, Font.color (rgba255 255 255 255 0.5), width shrink, htmlAttribute (Html.Attributes.class "tb-board-occupancy") ]
                            (text (String.fromInt board.occupiedCount ++ "/2 seated"))
                        , el [ Font.size 12, Font.color (rgba255 255 255 255 0.5), width fill, htmlAttribute (Html.Attributes.class "tb-board-last-activity") ]
                            (text (lastActivityLabel actions.nowMs board.lastActivityAt))
                        ]
                    , wrappedRow [ width fill, spacing 6, htmlAttribute (Html.Attributes.class "tb-board-status-row") ]
                        (List.map viewStateBadge badges)
                    ]
            }
        , wrappedRow [ width fill, spacing 8, htmlAttribute (Html.Attributes.class "tb-board-card-actions") ]
            ([ link
                [ width fill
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
                [ width fill
                , height (px 44)
                , htmlAttribute (Html.Attributes.class "tb-button tb-button-secondary")
                , Border.rounded 14
                , Font.size 14
                , Font.bold
                , padding 0
                , htmlAttribute (Html.Attributes.disabled actionLocked)
                , htmlAttribute (Html.Attributes.attribute "aria-busy" (if copyPending then "true" else "false"))
                ]
                { onPress =
                    if actionLocked then
                        Nothing

                    else
                        Just (actions.onCopy board.roomId)
                , label = el [ centerX, centerY ] (text (if copyPending then "Copying…" else "Copy"))
                }
             ]
                ++ (if board.isOwner then
                        [ Input.button
                            [ width fill
                            , height (px 44)
                            , htmlAttribute (Html.Attributes.class "tb-button tb-button-destructive")
                            , Border.rounded 14
                            , Font.size 14
                            , Font.bold
                            , padding 0
                            , htmlAttribute (Html.Attributes.disabled actionLocked)
                            , htmlAttribute (Html.Attributes.attribute "aria-busy" (if deletePending then "true" else "false"))
                            ]
                            { onPress =
                                if actionLocked then
                                    Nothing

                                else
                                    Just (actions.onDelete board.roomId)
                            , label = el [ centerX, centerY ] (text (if deletePending then "Deleting…" else "Delete"))
                            }
                        ]

                    else
                        []
                   )
            )
        ]


stateBadges : BoardSummary -> List ( VisualState, String )
stateBadges board =
    let
        base =
            [ ( stateVisual board.state, boardSummaryStateLabel board.state ) ]

        hasDisconnected =
            board.p1Status == "disconnected" || board.p2Status == "disconnected"

        isUnavailable =
            board.vacantCount <= 0
    in
    if hasDisconnected then
        base ++ [ ( ReservedVisual, "Disconnected/reserved" ) ]

    else if isUnavailable then
        base ++ [ ( UnavailableVisual, "Full/unavailable" ) ]

    else
        base


viewStateBadge : ( VisualState, String ) -> Element msg
viewStateBadge ( visual, label ) =
    let
        ( className, icon ) =
            case visual of
                WaitingVisual ->
                    ( "tb-board-state-badge is-waiting", "⏳ " )

                ActiveVisual ->
                    ( "tb-board-state-badge is-active", "▶ " )

                PausedVisual ->
                    ( "tb-board-state-badge is-paused", "⏸ " )

                CompleteVisual ->
                    ( "tb-board-state-badge is-complete", "✓ " )

                ReservedVisual ->
                    ( "tb-board-state-badge is-reserved", "⚠ " )

                UnavailableVisual ->
                    ( "tb-board-state-badge is-unavailable", "⛔ " )
    in
    el
        [ Font.size 12
        , htmlAttribute (Html.Attributes.class (className ++ " tb-board-state-reveal"))
        , htmlAttribute (Html.Attributes.attribute "aria-label" label)
        , htmlAttribute (Html.Attributes.attribute "data-motion-state" "confirmed")
        ]
        (text (icon ++ label))


stateVisual : String -> VisualState
stateVisual state =
    case state of
        "WaitingForPlayers" ->
            WaitingVisual

        "OneSeatOccupied" ->
            WaitingVisual

        "SessionActive" ->
            ActiveVisual

        "InProgress" ->
            ActiveVisual

        "SessionPaused" ->
            PausedVisual

        "BetweenRounds" ->
            CompleteVisual

        "Complete" ->
            CompleteVisual

        _ ->
            WaitingVisual


boardSummaryStateLabel : String -> String
boardSummaryStateLabel state =
    case state of
        "WaitingForPlayers" ->
            "Waiting for players"

        "OneSeatOccupied" ->
            "One seat occupied"

        "SessionActive" ->
            "In progress"

        "InProgress" ->
            "In progress"

        "SessionPaused" ->
            "Paused"

        "BetweenRounds" ->
            "Round complete"

        "Complete" ->
            "Round complete"

        _ ->
            "Waiting for players"


lastActivityLabel : Int -> Maybe Int -> String
lastActivityLabel nowMs maybeLastActivityMs =
    case maybeLastActivityMs of
        Nothing ->
            "Last activity unavailable"

        Just lastActivityMs ->
            let
                deltaMs =
                    max 0 (nowMs - lastActivityMs)
            in
            if deltaMs < 15000 then
                "Last activity: now"

            else if deltaMs < 60000 then
                "Last activity: " ++ String.fromInt (deltaMs // 1000) ++ "s ago"

            else if deltaMs < 3600000 then
                "Last activity: " ++ String.fromInt (deltaMs // 60000) ++ "m ago"

            else if deltaMs < 86400000 then
                "Last activity: " ++ String.fromInt (deltaMs // 3600000) ++ "h ago"

            else
                "Last activity: " ++ String.fromInt (deltaMs // 86400000) ++ "d ago"
