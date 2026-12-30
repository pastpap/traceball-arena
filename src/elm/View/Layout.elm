module View.Layout exposing (DesktopAppConfig, viewDesktopApp, MainTabsConfig, MobileAppConfig, viewMainTabs, viewMobileApp)

import Element exposing (Element, centerX, column, el, fill, height, padding, paddingXY, px, row, spacing, text, width)
import Element.Border as Border
import Element.Font as Font
import Element.Input as Input
import Html.Attributes


type alias MainTabsConfig msg =
    { setupActive : Bool
    , boardsActive : Bool
    , showSetup : msg
    , showBoards : msg
    }


viewMainTabs : MainTabsConfig msg -> Element msg
viewMainTabs config =
    row
        [ width fill
        , Element.htmlAttribute (Html.Attributes.class "tb-segmented")
        , Element.htmlAttribute (Html.Attributes.attribute "role" "group")
        , Element.htmlAttribute (Html.Attributes.attribute "aria-label" "Lobby section")
        , Border.rounded 28
        , padding 4
        , spacing 0
        ]
        [ gradientTabButton "Setup" config.setupActive config.showSetup
        , gradientTabButton "Boards" config.boardsActive config.showBoards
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
         , Element.htmlAttribute
            (Html.Attributes.class
                ("tb-segment-btn"
                    ++ (if active then
                            " is-active"

                        else
                            ""
                       )
                )
            )
         , Element.htmlAttribute (Html.Attributes.attribute "aria-pressed" (if active then "true" else "false"))
         , Element.htmlAttribute (Html.Attributes.attribute "data-motion-state" (if active then "active" else "inactive"))
         ]
        )
        { onPress = Just onPress, label = el [ centerX ] (text label) }


type alias MobileAppConfig msg =
    { showGame : Bool
    , header : Element msg
    , gameContent : Element msg
    , lobbyContent : Element msg
    , openGameStrip : Element msg
    }


viewMobileApp : MobileAppConfig msg -> Element msg
viewMobileApp config =
    column [ width fill ]
        [ config.header
        , if config.showGame then
            config.gameContent

          else
            column [ width fill, spacing 8 ]
                [ config.openGameStrip
                , config.lobbyContent
                ]
        ]


type alias DesktopAppConfig msg =
    { hasGame : Bool
    , header : Element msg
    , content : Element msg
    }


viewDesktopApp : DesktopAppConfig msg -> Element msg
viewDesktopApp config =
    column [ width fill ]
        [ config.header
        , if config.hasGame then
            column [ width fill ] [ config.content ]

          else
            config.content
        ]
