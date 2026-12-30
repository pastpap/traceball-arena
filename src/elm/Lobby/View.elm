module Lobby.View exposing (LobbyCardConfig, LocalLobbyConfig, OnlineLobbyConfig, viewInviteCard, viewLobbyCard, viewLocalLobbyContent, viewOnlineLobbyContent)

import Element exposing (..)
import Element.Border as Border
import Element.Font as Font
import Element.Input as Input
import Html
import Html.Attributes
import Html.Events
import Local.Types exposing (LocalGame)


type alias LobbyCardConfig msg =
    { localTabActive : Bool
    , onOnlineTab : msg
    , onLocalTab : msg
    , localContent : Element msg
    , onlineContent : Element msg
    }


viewLobbyCard : LobbyCardConfig msg -> Element msg
viewLobbyCard config =
    column
        [ width fill
        , htmlAttribute (Html.Attributes.class "tb-lobby-card tb-surface tb-motion-region")
        , htmlAttribute (Html.Attributes.attribute "data-motion-surface" "lobby-panel")
        , Border.rounded 20
        , padding 20
        , spacing 16
        ]
        [ el [ Font.bold, Font.size 20, htmlAttribute (Html.Attributes.class "tb-lobby-title") ]
            (text
                (if config.localTabActive then
                    "Local same-screen PvP"

                 else
                    "Online game"
                )
            )
        , paragraph [ width fill, Font.size 13, Font.color (rgba255 255 255 255 100), spacing 4, htmlAttribute (Html.Attributes.class "tb-lobby-helper") ]
            [ text
                (if config.localTabActive then
                    "Players face each other and play on this device. The pitch stays fixed for local play."

                 else
                    "Open a board as watcher, then choose an open seat when you are ready to play."
                )
            ]
        , row
            [ width fill
            , htmlAttribute (Html.Attributes.class "tb-segmented")
            , htmlAttribute (Html.Attributes.attribute "role" "group")
            , htmlAttribute (Html.Attributes.attribute "aria-label" "Game mode")
            , Border.rounded 28
            , padding 4
            , spacing 0
            ]
            [ gradientTabButton "Online" (not config.localTabActive) config.onOnlineTab
            , gradientTabButton "Local" config.localTabActive config.onLocalTab
            ]
        , if config.localTabActive then
            config.localContent

          else
            config.onlineContent
        ]


gradientTabButton : String -> Bool -> msg -> Element msg
gradientTabButton label active onPress =
    Input.button
        ([ width fill
         , height (px 44)
         , paddingXY 0 11
         , Border.rounded 20
         , Font.bold
         , Font.size 15
         , htmlAttribute
            (Html.Attributes.class
                ("tb-segment-btn"
                    ++ (if active then
                            " is-active"

                        else
                            ""
                       )
                )
            )
         , htmlAttribute (Html.Attributes.attribute "aria-pressed" (if active then "true" else "false"))
         , htmlAttribute (Html.Attributes.attribute "data-motion-state" (if active then "active" else "inactive"))
         ]
        )
        { onPress = Just onPress, label = el [ centerX ] (text label) }


type alias OnlineLobbyConfig msg =
    { playerName : String
    , draftBoardCode : String
    , boardCode : String
    , inviteUrl : Maybe String
    , timerControl : Element msg
    , connectionStatus : String
    , error : Maybe String
    , createPending : Bool
    , watchPending : Bool
    , copyPending : Bool
    , statusMessage : Maybe String
    , onPlayerName : String -> msg
    , onBoardCode : String -> msg
    , onWatchBoard : msg
    , onCreateBoard : msg
    , onCopyBoardLink : String -> msg
    , onOpenCreatedBoard : msg
    }


viewOnlineLobbyContent : OnlineLobbyConfig msg -> Element msg
viewOnlineLobbyContent config =
    let
        disableCreate =
            config.createPending || config.watchPending

        disableWatch =
            config.watchPending || config.createPending
    in
    column
        [ width fill
        , spacing 14
        , htmlAttribute (Html.Attributes.class "tb-lobby-content tb-online-content")
        , htmlAttribute (Html.Attributes.attribute "data-motion-panel" "online")
        ]
        [ column [ width fill, spacing 6 ]
            [ el [ Font.size 13, Font.bold, htmlAttribute (Html.Attributes.class "tb-field-label") ] (text "Your name")
            , Input.text
                (formFieldAttrs ++ [ htmlAttribute (Html.Attributes.id "playerNameInput") ])
                { onChange = config.onPlayerName
                , text = config.playerName
                , placeholder = Just (Input.placeholder formPlaceholderAttrs (text "Your name"))
                , label = Input.labelHidden "Your name"
                }
            ]
        , case config.inviteUrl of
            Just inviteUrl ->
                viewInviteCard
                    { boardCode = config.boardCode
                    , inviteUrl = inviteUrl
                    , copyPending = config.copyPending
                    , onCopyBoardLink = config.onCopyBoardLink
                    , onOpenCreatedBoard = config.onOpenCreatedBoard
                    }

            Nothing ->
                column
                    (formSubpanelAttrs ++ [ spacing 10, htmlAttribute (Html.Attributes.class "tb-create-panel") ])
                    [ el [ Font.size 13, Font.bold, htmlAttribute (Html.Attributes.class "tb-field-label") ] (text "Create board")
                    , el [ Font.size 12, htmlAttribute (Html.Attributes.class "tb-create-copy") ] (text "Starts you as Blue")
                    , Input.button
                        ([ width fill
                         , htmlAttribute (Html.Attributes.class "tb-button tb-button-primary tb-create-button")
                         , padding 15
                         , Border.rounded 14
                         , Font.bold
                         , Font.size 15
                         , htmlAttribute (Html.Attributes.id "elmCreateBoard")
                         ]
                            ++ busyAttrs disableCreate config.createPending
                        )
                        { onPress =
                            if disableCreate then
                                Nothing

                            else
                                Just config.onCreateBoard
                        , label =
                            el [ centerX ]
                                (text
                                    (if config.createPending then
                                        "Creating board…"

                                     else
                                        "Create board as Blue"
                                    )
                                )
                        }
                    ]
        , column [ width fill, spacing 6 ]
            [ el [ Font.size 13, Font.bold, htmlAttribute (Html.Attributes.class "tb-field-label") ] (text "Move timer")
            , el [ width fill, htmlAttribute (Html.Attributes.class "tb-timer-control") ] config.timerControl
            ]
        , column
            (formSubpanelAttrs ++ [ spacing 10, htmlAttribute (Html.Attributes.class "tb-watch-panel") ])
            [ el [ Font.size 13, Font.bold, htmlAttribute (Html.Attributes.class "tb-field-label") ] (text "Join or watch by board code")
            , Input.text
                (formFieldAttrs ++ [ htmlAttribute (Html.Attributes.id "boardCodeInput") ])
                { onChange = config.onBoardCode
                , text = config.draftBoardCode
                , placeholder = Just (Input.placeholder formPlaceholderAttrs (text "Board code"))
                , label = Input.labelHidden "Board code"
                }
            , el
                [ Font.size 12
                , htmlAttribute (Html.Attributes.class "tb-watch-help")
                ]
                (text
                    (if String.isEmpty config.draftBoardCode then
                        "Enter the 6-character code to open a board."

                     else
                        "Watch without taking a seat; join a seat or waiting list only when available."
                    )
                )
            , Input.button
                ([ width fill
                 , htmlAttribute (Html.Attributes.class "tb-button tb-button-secondary")
                 , padding 15
                 , Border.rounded 14
                 , Font.bold
                 , Font.size 15
                 , htmlAttribute (Html.Attributes.id "watchBoardButton")
                 ]
                    ++ busyAttrs disableWatch config.watchPending
                )
                { onPress =
                    if disableWatch then
                        Nothing

                    else
                        Just config.onWatchBoard
                , label =
                    el [ centerX ]
                        (text
                            (if config.watchPending then
                                "Opening board…"

                             else
                                "Watch board"
                            )
                        )
                }
            ]
        , case config.statusMessage of
            Just message ->
                html <|
                    Html.div
                        [ Html.Attributes.class "tb-inline-status"
                        , Html.Attributes.attribute "aria-live" "polite"
                        , Html.Attributes.attribute "role" "status"
                        ]
                        [ Html.text message ]

            Nothing ->
                none
        , el [ Font.size 12, Font.color (rgba255 255 255 255 55), htmlAttribute (Html.Attributes.class "tb-connection-status") ]
            (text ("Connection: " ++ config.connectionStatus))
        , case config.error of
            Just e ->
                el [ Font.color (rgb255 255 100 80), Font.size 13, htmlAttribute (Html.Attributes.class "tb-field-error") ] (text e)

            Nothing ->
                none
        ]


type alias InviteCardConfig msg =
    { boardCode : String
    , inviteUrl : String
    , copyPending : Bool
    , onCopyBoardLink : String -> msg
    , onOpenCreatedBoard : msg
    }


viewInviteCard : InviteCardConfig msg -> Element msg
viewInviteCard config =
    html <|
        Html.section
            [ Html.Attributes.class "invite tb-invite-reveal"
            , Html.Attributes.id "inviteCard"
            , Html.Attributes.attribute "data-motion-state" "confirmed"
            ]
            [ Html.div [ Html.Attributes.class "invite-copy-panel" ]
                [ Html.div [ Html.Attributes.class "invite-board-code" ]
                    [ Html.span [] [ Html.text "Board code" ]
                    , Html.strong [] [ Html.text config.boardCode ]
                    ]
                , Html.label [ Html.Attributes.for "inviteUrl" ] [ Html.text "Share this board" ]
                , Html.input
                    [ Html.Attributes.id "inviteUrl"
                    , Html.Attributes.type_ "text"
                    , Html.Attributes.readonly True
                    , Html.Attributes.value config.inviteUrl
                    ]
                    []
                , Html.div [ Html.Attributes.class "invite-actions" ]
                    [ Html.button
                        [ Html.Attributes.id "openCreatedBoard"
                        , Html.Attributes.type_ "button"
                        , Html.Attributes.class "primary"
                        , Html.Events.onClick config.onOpenCreatedBoard
                        ]
                        [ Html.text "Open game now" ]
                    , Html.button
                        [ Html.Attributes.id "copyInviteCard"
                        , Html.Attributes.type_ "button"
                        , Html.Attributes.class "compact"
                        , Html.Attributes.disabled config.copyPending
                        , Html.Attributes.attribute "aria-busy"
                            (if config.copyPending then
                                "true"

                             else
                                "false"
                            )
                        , Html.Events.onClick (config.onCopyBoardLink config.boardCode)
                        ]
                        [ Html.text
                            (if config.copyPending then
                                "Copying…"

                             else
                                "Copy link"
                            )
                        ]
                    ]
                ]
            , Html.img
                [ Html.Attributes.class "invite-qr"
                , Html.Attributes.src ("/api/qr?room=" ++ config.boardCode)
                , Html.Attributes.alt ("QR code for board " ++ config.boardCode)
                ]
                []
            ]


type alias LocalLobbyConfig msg =
    { localGame : Maybe LocalGame
    , viewportWidth : Int
    , localBlueName : String
    , localRedName : String
    , timerControl : Element msg
    , hasOnlineBoard : Bool
    , confirmLeaveOnlineForLocal : Bool
    , onResumeSavedGame : msg
    , onDiscardSavedGame : msg
    , onBlueName : String -> msg
    , onRedName : String -> msg
    , onStartLocalMatch : msg
    }


viewLocalLobbyContent : LocalLobbyConfig msg -> Element msg
viewLocalLobbyContent config =
    column
        [ width fill
        , spacing 14
        , htmlAttribute (Html.Attributes.class "tb-lobby-content tb-local-content")
        , htmlAttribute (Html.Attributes.attribute "data-motion-panel" "local")
        ]
        [ case config.localGame of
            Just localGame ->
                viewPausedLocalGameCard config localGame

            Nothing ->
                none
        , column [ width fill, spacing 6 ]
            [ el [ Font.size 13, Font.bold, htmlAttribute (Html.Attributes.class "tb-field-label") ] (text "Blue player name")
            , Input.text
                formFieldAttrs
                { onChange = config.onBlueName
                , text = config.localBlueName
                , placeholder = Just (Input.placeholder formPlaceholderAttrs (text "Blue"))
                , label = Input.labelHidden "Blue player name"
                }
            ]
        , column [ width fill, spacing 6 ]
            [ el [ Font.size 13, Font.bold, htmlAttribute (Html.Attributes.class "tb-field-label") ] (text "Red player name")
            , Input.text
                formFieldAttrs
                { onChange = config.onRedName
                , text = config.localRedName
                , placeholder = Just (Input.placeholder formPlaceholderAttrs (text "Red"))
                , label = Input.labelHidden "Red player name"
                }
            ]
        , column [ width fill, spacing 6 ]
            [ el [ Font.size 13, Font.bold, htmlAttribute (Html.Attributes.class "tb-field-label") ] (text "Move timer")
            , el [ width fill, htmlAttribute (Html.Attributes.class "tb-timer-control") ] config.timerControl
            ]
        , if config.hasOnlineBoard then
            column
                [ width fill
                , spacing 6
                , htmlAttribute (Html.Attributes.class "tb-status tb-status-warning")
                , Border.rounded 10
                , Border.width 1
                , padding 12
                ]
                [ el [ Font.bold, Font.size 13, Font.color (rgb255 255 233 166), htmlAttribute (Html.Attributes.class "tb-status-title") ]
                    (text "Starting local play leaves the current online board")
                , el [ Font.size 13, Font.color (rgb255 239 243 225), htmlAttribute (Html.Attributes.class "tb-status-copy") ]
                    (text
                        (if config.confirmLeaveOnlineForLocal then
                            "Press the button again to confirm. The online board will be disconnected and the URL will be cleared."

                         else
                            "Your online seat and board route stay active until local play starts."
                        )
                    )
                ]

          else
            none
        , Input.button
            [ width fill
            , htmlAttribute (Html.Attributes.class "tb-button tb-button-primary")
            , padding 15
            , Border.rounded 14
            , Font.bold
            , Font.size 15
            ]
            { onPress = Just config.onStartLocalMatch
            , label =
                el [ centerX ]
                    (text
                        (if config.hasOnlineBoard && config.confirmLeaveOnlineForLocal then
                            "Leave online board and start local match"

                         else
                            "Start local match"
                        )
                    )
            }
        ]


viewPausedLocalGameCard : LocalLobbyConfig msg -> LocalGame -> Element msg
viewPausedLocalGameCard config localGame =
    if config.viewportWidth <= 640 then
        column
            [ width fill
            , htmlAttribute (Html.Attributes.class "tb-surface tb-saved-game-reveal")
            , htmlAttribute (Html.Attributes.attribute "data-motion-state" "confirmed")
            , Border.rounded 18
            , Border.width 1
            , padding 14
            , spacing 12
            ]
            [ column [ width fill, spacing 4 ]
                [ el [ Font.bold, Font.size 15, Font.color (rgb255 244 255 246), htmlAttribute (Html.Attributes.class "tb-saved-title") ] (text "Paused local game")
                , el [ Font.size 13, Font.color (rgb255 199 220 204), htmlAttribute (Html.Attributes.class "tb-saved-copy") ]
                    (text (localGame.blueName ++ " vs " ++ localGame.redName))
                ]
            , Input.button
                [ width fill
                , htmlAttribute (Html.Attributes.class "tb-button tb-button-primary")
                , Border.rounded 16
                , paddingXY 0 12
                , Font.bold
                , Font.size 14
                ]
                { onPress = Just config.onResumeSavedGame, label = el [ centerX ] (text "Resume saved game") }
            , Input.button
                [ width fill
                , htmlAttribute (Html.Attributes.class "tb-button tb-button-ghost")
                , Border.rounded 16
                , paddingXY 0 12
                , Font.size 14
                ]
                { onPress = Just config.onDiscardSavedGame, label = el [ centerX ] (text "Discard") }
            ]

    else
        row
            [ width fill
            , htmlAttribute (Html.Attributes.class "tb-surface tb-saved-game-reveal")
            , htmlAttribute (Html.Attributes.attribute "data-motion-state" "confirmed")
            , Border.rounded 10
            , Border.width 1
            , padding 14
            , spacing 10
            ]
            [ column [ width fill, spacing 4 ]
                [ el [ Font.bold, Font.size 14, htmlAttribute (Html.Attributes.class "tb-saved-title") ] (text "Paused local game")
                , el [ Font.size 13, Font.color (rgba255 255 255 255 100), htmlAttribute (Html.Attributes.class "tb-saved-copy") ]
                    (text (localGame.blueName ++ " vs " ++ localGame.redName))
                ]
            , column [ spacing 8, alignRight ]
                [ Input.button
                    [ htmlAttribute (Html.Attributes.class "tb-button tb-button-primary")
                    , Border.rounded 20
                    , paddingXY 16 9
                    , Font.bold
                    , Font.size 13
                    ]
                    { onPress = Just config.onResumeSavedGame, label = text "Resume saved game" }
                , Input.button
                    [ htmlAttribute (Html.Attributes.class "tb-button tb-button-ghost")
                    , Border.rounded 20
                    , paddingXY 16 9
                    , Font.size 13
                    ]
                    { onPress = Just config.onDiscardSavedGame, label = text "Discard" }
                ]
            ]


formFieldAttrs : List (Attribute msg)
formFieldAttrs =
    [ width fill
    , htmlAttribute (Html.Attributes.class "tb-input")
    , Border.width 1
    , Border.rounded 12
    , Font.color (rgb255 29 29 31)
    , paddingXY 14 12
    ]


formPlaceholderAttrs : List (Attribute msg)
formPlaceholderAttrs =
    [ Font.color (rgba255 110 110 115 170) ]


formSubpanelAttrs : List (Attribute msg)
formSubpanelAttrs =
    [ width fill
    , htmlAttribute (Html.Attributes.class "tb-subpanel")
    , Border.width 1
    , Border.rounded 12
    , padding 12
    ]


busyAttrs : Bool -> Bool -> List (Attribute msg)
busyAttrs disabled isBusy =
    [ htmlAttribute (Html.Attributes.disabled disabled)
    , htmlAttribute (Html.Attributes.attribute "aria-busy" (if isBusy then "true" else "false"))
    ]
