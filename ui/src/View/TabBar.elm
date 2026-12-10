module View.TabBar exposing (viewTabBar)

{-| The Tab Bar (spec 5.5), with tab colours (FR-TAB-06).
-}

import Dict
import Html exposing (Html, button, div, span, text)
import Html.Attributes exposing (attribute, class, classList, id, tabindex, title)
import Html.Events exposing (on, onClick, stopPropagationOn)
import Json.Decode as D
import Path
import Text
import Types exposing (..)
import View.Common exposing (dropTarget, middleClick, viewIf)
import View.Icons exposing (ownFolderIcon)
import View.TitleBar exposing (dragRegion)


viewTabBar : Model -> Html Msg
viewTabBar model =
    div ([ class "tabbar", attribute "role" "tablist" ] ++ dragRegion model)
        -- Tabs shrink to fit, down to 120 px; beyond that the strip scrolls with
        -- ◀ ▶ and the mouse wheel (REQ-042).
        ([ viewIf model.tabsOverflow (scrollButton "‹" Text.scrollTabsLeft -240)
         , div
            [ id tabStripId
            , class "tab-strip"
            , on "wheel"
                (D.map2 (\dx dy -> ScrollTabs (dx + dy))
                    (D.field "deltaX" D.float)
                    (D.field "deltaY" D.float)
                )
            ]
            (List.map (viewTab model) model.tabs)
         , viewIf model.tabsOverflow (scrollButton "›" Text.scrollTabsRight 240)
         ]
            ++ [ button [ class "newtab", onClick NewTab, title Text.newTab, tabindex -1 ] [ text "+" ]

               -- Empty space after the tabs moves the window (spec 5.1).
               , div ([ class "tabbar-space" ] ++ dragRegion model) []
               ]
        )


{-| A tab takes the colour of its folder or of the nearest folder above it
that has one, so it keeps the colour in sub-folders (REQ-012, spec 6.4.5).
-}
tabColour : Model -> String -> Maybe String
tabColour model path =
    case Dict.get path model.folderColours of
        Just colour ->
            Just colour

        Nothing ->
            if Dict.isEmpty model.folderColours then
                Nothing

            else
                Path.parent model.sep path |> Maybe.andThen (tabColour model)


{-| REQ-027: the own icon of the tab's folder or the nearest folder above it
that has one, and a cloud badge inside an online drive (REQ-028). Plain
folders show nothing, as before.
-}
viewTabIcon : Model -> String -> Html Msg
viewTabIcon model path =
    let
        nearest p =
            case ownFolderIcon model p of
                Just url ->
                    Just ( p, url )

                Nothing ->
                    Path.parent model.sep p |> Maybe.andThen nearest

        cloud =
            cloudRootOf model path

        badge =
            case cloud of
                Just root ->
                    span [ class ("icon tab-cloud cloud cloud-" ++ root.provider), title (Text.onlineDrive root.provider) ] []

                Nothing ->
                    text ""
    in
    case nearest path of
        Just ( from, url ) ->
            span [ class "tab-icons" ]
                [ Html.img [ class "sysicon", Html.Attributes.src url, Html.Attributes.alt "", attribute "draggable" "false" ] []

                -- The online drive's own folder icon already says which drive it is.
                , viewIf (Maybe.map .path cloud /= Just from) badge
                ]

        Nothing ->
            span [ class "tab-icons" ] [ badge ]


scrollButton : String -> String -> Float -> Html Msg
scrollButton glyph label delta =
    button
        [ class "tab-scroll"
        , onClick (ScrollTabs delta)
        , title label
        , attribute "aria-label" label
        , tabindex -1
        ]
        [ text glyph ]


viewTab : Model -> Tab -> Html Msg
viewTab model tab =
    let
        dragOver =
            case model.drag of
                Just (MoveTab d) ->
                    d.moved && d.over == Just tab.id && d.tabId /= tab.id

                _ ->
                    False
    in
    div
        ([ class "tab"
         , classList
            [ ( "active", tab.id == model.active )
            , ( "tab-drop", dragOver )
            , ( "tc-" ++ Maybe.withDefault "" (tabColour model tab.path), tabColour model tab.path /= Nothing )
            ]
         , on "mousedown"
            (D.map2 Tuple.pair (D.field "button" D.int) (D.field "clientX" D.float)
                |> D.andThen
                    (\( b, x ) ->
                        if b == 0 then
                            D.succeed (TabMouseDown tab.id x)

                        else
                            D.fail "not the left button"
                    )
            )
         , on "mouseover" (D.succeed (TabHover tab.id))
         , attribute "role" "tab"
         , onClick (ActivateTab tab.id)
         , on "auxclick" (middleClick (CloseTab tab.id))

         -- Double-click closes the tab (REQ-040).
         , on "dblclick" (D.succeed (CloseTab tab.id))
         , id (tabElementId tab.id)
         , title tab.path
         ]
            ++ dropTarget model (DropFolder tab.path) tab.path
        )
        [ viewIf (tab.search == Nothing) (viewTabIcon model tab.path)
        , viewIf (isFiltering tab) (span [ class "icon filter", title Text.filtered ] [])
        , case tab.search of
            Just search ->
                span [ class "label search" ] [ text (Text.searchTabLabel search.query) ]

            Nothing ->
                span [ class "label" ] [ text (Path.name model.sep tab.path) ]
        , button
            [ class "close"
            , stopPropagationOn "click" (D.succeed ( CloseTab tab.id, True ))
            , title Text.closeTab
            , tabindex -1
            ]
            [ text "×" ]
        ]
