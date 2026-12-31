module View.Header exposing (DesktopGameConfig, HeroStatus, viewDesktopGame, viewHtml, MobileActions, viewMobileGame, viewMobileLobby, viewMobileOpenGameStrip)

import Element exposing (Element, alignRight, centerX, centerY, el, fill, height, inFront, none, paddingXY, px, rgb255, rgba255, row, spacing, text, width)
import Element.Background as Bg
import Element.Border as Border
import Element.Font as Font
import Element.Input as Input
import Html exposing (Html)
import Html.Events
import Html.Attributes


type alias MobileActions msg =
    { toggleLobby : msg
    , openMenu : msg
    }


viewMobileGame : MobileActions msg -> Element msg
viewMobileGame actions =
    row
        [ width fill
        , centerY
        , paddingXY 10 8
        , spacing 8
        , Border.rounded 22
        , Border.width 1
        , Border.color (rgba255 0 0 0 31)
        , Bg.color (rgba255 255 255 255 240)
        , Font.color (rgb255 29 29 31)
        , Element.htmlAttribute (Html.Attributes.class "tb-mobile-lobby-header tb-play-header tb-surface")
        ]
        [ Input.button
            [ width (px 44)
            , height (px 44)
            , Border.rounded 16
            , Border.width 1
            , Border.color (rgba255 0 0 0 31)
            , Bg.color (rgba255 255 255 255 240)
            , Font.size 22
            , Font.color (rgb255 29 29 31)
            , Element.htmlAttribute (Html.Attributes.class "tb-mobile-lobby-menu-btn tb-play-header-control tb-button tb-button-ghost")
            ]
            { onPress = Just actions.toggleLobby
            , label = el [ centerX, centerY, Font.color (rgb255 29 29 31), Element.htmlAttribute (Html.Attributes.attribute "aria-label" "Open lobby") ] (text "←")
            }
        , el [ width fill, centerX, Font.size 17, Font.bold, Font.color (rgb255 29 29 31), Element.htmlAttribute (Html.Attributes.class "tb-play-header-title") ] (text "Game")
        , Input.button
            [ width (px 44)
            , height (px 44)
            , Border.rounded 16
            , Border.width 1
            , Border.color (rgba255 0 0 0 31)
            , Bg.color (rgba255 255 255 255 240)
            , Font.size 20
            , Font.color (rgb255 29 29 31)
            , Element.htmlAttribute (Html.Attributes.class "tb-mobile-lobby-menu-btn tb-play-header-control tb-button tb-button-ghost")
            ]
            { onPress = Just actions.openMenu
            , label = el [ centerX, centerY, Font.color (rgb255 29 29 31), Element.htmlAttribute (Html.Attributes.attribute "aria-label" "Open app menu") ] (text "☰")
            }
        ]


viewMobileLobby : MobileActions msg -> Element msg
viewMobileLobby actions =
    row
        [ width fill
        , centerY
        , paddingXY 10 8
        , spacing 10
        , Border.rounded 22
        , Border.width 1
        , Element.htmlAttribute (Html.Attributes.class "tb-mobile-lobby-header")
        ]
        [ row [ spacing 10, centerY ]
            [ Element.html <| Html.img [ Html.Attributes.class "hero-icon", Html.Attributes.src "/icon.svg", Html.Attributes.alt "" ] []
            , el [ Font.size 17, Font.bold, Element.htmlAttribute (Html.Attributes.class "tb-mobile-lobby-title") ] (text "Traceball Arena")
            ]
        , el [ alignRight ] <|
            Input.button
                [ width (px 44)
                , height (px 44)
                , Border.rounded 16
                , Border.width 1
                , Font.size 20
                , Element.htmlAttribute (Html.Attributes.class "tb-mobile-lobby-menu-btn")
                ]
                { onPress = Just actions.openMenu
                , label = el [ centerX, centerY, Element.htmlAttribute (Html.Attributes.attribute "aria-label" "Open app menu") ] (text "☰")
                }
        ]


viewMobileOpenGameStrip : MobileActions msg -> Element msg
viewMobileOpenGameStrip actions =
    row
        [ width fill
        , spacing 10
        , centerY
        , paddingXY 12 10
        , Border.rounded 18
        , Border.width 1
        , Element.htmlAttribute (Html.Attributes.class "tb-mobile-open-game-strip")
        ]
        [ el [ width fill, Font.size 13, Font.semiBold, Element.htmlAttribute (Html.Attributes.class "tb-mobile-open-game-copy") ] (text "Game in progress")
        , Input.button
            [ paddingXY 12 8
            , Border.rounded 14
            , Border.width 1
            , Font.bold
            , Font.size 13
            , Element.htmlAttribute (Html.Attributes.class "tb-mobile-open-game-btn")
            ]
            { onPress = Just actions.toggleLobby, label = text "Open Game" }
        ]


type alias HeroStatus =
    { boardCode : String
    , roleText : String
    , roleClass : String
    , turnText : String
    }


type alias DesktopGameConfig msg =
    { status : HeroStatus
    , roleContainerClass : String
    , lobbyOpen : Bool
    , toggleLobby : msg
    , openMenu : msg
    }


viewDesktopGame : DesktopGameConfig msg -> Element msg
viewDesktopGame config =
    let
        headerClass =
            if config.lobbyOpen then
                "hero hero-lobby-open-header"

            else
                "hero"

        statusCluster =
            row
                [ spacing 9
                , centerY
                , Element.htmlAttribute (Html.Attributes.class "hero-game-status")
                ]
                [ el [ Element.htmlAttribute (Html.Attributes.class "hero-board-code"), Font.size 16, Font.bold ] (text config.status.boardCode)
                , el [ Element.htmlAttribute (Html.Attributes.class config.roleContainerClass) ] <|
                    row [ spacing 6, centerY ] <|
                        (if String.isEmpty config.status.roleClass then
                            []

                         else
                            [ el [ Element.htmlAttribute (Html.Attributes.class ("hero-role-dot " ++ config.status.roleClass)) ] none ]
                        )
                            ++ [ el [ Element.htmlAttribute (Html.Attributes.class "hero-role-text"), Font.size 13, Font.semiBold ] (text config.status.roleText) ]
                , el [ Element.htmlAttribute (Html.Attributes.class "hero-turn-state"), Font.size 13, Font.semiBold ] (text config.status.turnText)
                ]
    in
    if config.lobbyOpen then
        el [ width fill, Element.htmlAttribute (Html.Attributes.class headerClass) ] <|
            row [ width fill, centerY, spacing 10, Element.htmlAttribute (Html.Attributes.class "hero-game-header-row") ]
                [ row [ spacing 9, centerY, Element.htmlAttribute (Html.Attributes.class "hero-brand") ]
                    [ Element.html <| Html.img [ Html.Attributes.class "hero-icon", Html.Attributes.src "/icon.svg", Html.Attributes.alt "" ] []
                    , el [ Element.htmlAttribute (Html.Attributes.class "hero-title"), Font.size 15, Font.bold ] (text "Traceball Arena")
                    ]
                , statusCluster
                , row [ alignRight, spacing 7, centerY, Element.htmlAttribute (Html.Attributes.class "hero-actions") ]
                    [ Input.button
                        [ Element.htmlAttribute (Html.Attributes.class "hero-lobby-btn"), Font.size 13, Font.semiBold ]
                        { onPress = Just config.toggleLobby, label = text "Lobby" }
                    , Element.html <|
                        Html.button
                            [ Html.Attributes.type_ "button"
                            , Html.Attributes.class "app-menu-button"
                            , Html.Attributes.attribute "aria-label" "Open app menu"
                            , Html.Events.onClick config.openMenu
                            ]
                            [ Html.span [ Html.Attributes.attribute "aria-hidden" "true" ] [ Html.text "☰" ] ]
                    ]
                ]

    else
        el
            [ width fill
            , Element.htmlAttribute (Html.Attributes.class headerClass)
            , inFront <|
                el [ centerX, centerY ] statusCluster
            ]
        <|
            row [ width fill, centerY ]
                [ row [ spacing 9, centerY, Element.htmlAttribute (Html.Attributes.class "hero-brand") ]
                    [ Element.html <| Html.img [ Html.Attributes.class "hero-icon", Html.Attributes.src "/icon.svg", Html.Attributes.alt "" ] []
                    , el [ Element.htmlAttribute (Html.Attributes.class "hero-title"), Font.size 15, Font.bold ] (text "Traceball Arena")
                    ]
                , row [ alignRight, spacing 7, centerY, Element.htmlAttribute (Html.Attributes.class "hero-actions") ]
                    [ Input.button
                        [ Element.htmlAttribute (Html.Attributes.class "hero-lobby-btn"), Font.size 13, Font.semiBold ]
                        { onPress = Just config.toggleLobby, label = text "Lobby" }
                    , Element.html <|
                        Html.button
                            [ Html.Attributes.type_ "button"
                            , Html.Attributes.class "app-menu-button"
                            , Html.Attributes.attribute "aria-label" "Open app menu"
                            , Html.Events.onClick config.openMenu
                            ]
                            [ Html.span [ Html.Attributes.attribute "aria-hidden" "true" ] [ Html.text "☰" ] ]
                    ]
                ]


viewHtml : Bool -> DesktopGameConfig msg -> Html msg
viewHtml hasGame config =
    Html.section
        [ Html.Attributes.class "hero" ]
        [ Html.div
            [ Html.Attributes.class "hero-copy" ]
            [ Html.p [ Html.Attributes.class "eyebrow" ] [ Html.text "Realtime paper-soccer" ]
            , Html.h1 [] [ Html.text "Traceball Arena" ]
            , Html.p [ Html.Attributes.class "lede" ] [ Html.text "Draw one line per move, bounce from old points and walls, and sneak the ball into the other gate." ]
            ]
        , Html.div
            [ Html.Attributes.class "hero-brand" ]
            [ Html.img [ Html.Attributes.class "hero-icon", Html.Attributes.src "/icon.svg", Html.Attributes.alt "" ] []
            , Html.span [ Html.Attributes.class "hero-title" ] [ Html.text "Traceball Arena" ]
            ]
        , if hasGame then
            Html.div
                [ Html.Attributes.class "hero-game-status" ]
                [ Html.span [ Html.Attributes.class "hero-board-code" ] [ Html.text config.status.boardCode ]
                , Html.span [ Html.Attributes.class config.roleContainerClass ]
                    (if String.isEmpty config.status.roleClass then
                        [ Html.text config.status.roleText ]

                     else
                        [ Html.span [ Html.Attributes.class ("hero-role-dot " ++ config.status.roleClass) ] []
                        , Html.text config.status.roleText
                        ]
                    )
                , Html.span [ Html.Attributes.class "hero-turn-state" ] [ Html.text config.status.turnText ]
                ]

          else
            Html.text ""
        , Html.div
            [ Html.Attributes.class "hero-actions" ]
            [ if hasGame then
                Html.button
                    [ Html.Attributes.type_ "button"
                    , Html.Attributes.class "hero-lobby-btn"
                    , Html.Events.onClick config.toggleLobby
                    ]
                    [ Html.text "Lobby" ]

              else
                Html.text ""
            , Html.button
                [ Html.Attributes.type_ "button"
                , Html.Attributes.class "app-menu-button"
                , Html.Attributes.attribute "aria-label" "Open app menu"
                , Html.Events.onClick config.openMenu
                ]
                [ Html.span [ Html.Attributes.attribute "aria-hidden" "true" ] [ Html.text "☰" ] ]
            ]
        ]
