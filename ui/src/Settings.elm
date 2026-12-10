module Settings exposing (Settings, decoder, default)

{-| The parts of settings.toml the UI uses (spec 8.3). The backend always
sends every field, filled in with defaults.
-}

import Json.Decode as D


type alias Settings =
    { theme : String

    -- The light theme's look (spec 3.2): "studio", "typewriter", "explorer" or "modern".
    , style : String

    -- Each tab keeps its own open topic (REQ-041).
    , topicPerTab : Bool

    -- "browser" or "classic" (spec 5.1), and whether the system title bar is used.
    , layoutStyle : String
    , systemTitleBar : Bool
    , startupFolder : String
    , restoreTabs : Bool
    , keepFilterOnNavigate : Bool
    , confirmDelete : Bool
    , confirmExtensionChange : Bool
    , menuBar : Bool
    , toolbar : Bool
    , bookmarkBar : Bool
    , tabBar : Bool
    , addressBar : Bool
    , statusBar : Bool
    , sidebarVisible : Bool
    , sidebarSide : String
    , sidebarWidth : Float
    , sidebarMode : String
    , columns : List String

    -- (column, descending)
    , sort : List ( String, Bool )
    , foldersFirst : Bool
    , showHidden : Bool
    , showExtensions : Bool
    , dateFormat : String
    , icons : String
    }


default : Settings
default =
    { theme = "system"
    , style = "studio"
    , topicPerTab = True
    , layoutStyle = "browser"
    , systemTitleBar = False
    , startupFolder = "last"
    , restoreTabs = True
    , keepFilterOnNavigate = False
    , confirmDelete = False
    , confirmExtensionChange = True
    , menuBar = True
    , toolbar = True
    , bookmarkBar = True
    , tabBar = True
    , addressBar = True
    , statusBar = True
    , sidebarVisible = True
    , sidebarSide = "left"
    , sidebarWidth = 260
    , sidebarMode = "tree"
    , columns = [ "name", "modified", "created", "size", "type", "sync" ]
    , sort = [ ( "name", False ) ]
    , foldersFirst = True
    , showHidden = False
    , showExtensions = True
    , dateFormat = "yyyy-MM-dd HH:mm"
    , icons = "system"
    }


decoder : D.Decoder Settings
decoder =
    let
        general field =
            D.at [ "general", field ]

        layout field =
            D.at [ "layout", field ] D.bool

        sidebar field =
            D.at [ "layout", "sidebar", field ]

        view field =
            D.at [ "view", "default", field ]
    in
    D.succeed Settings
        |> andMap (general "theme" D.string)
        |> andMap (D.oneOf [ general "style" D.string, D.succeed "studio" ])
        |> andMap (D.oneOf [ general "topicPerTab" D.bool, D.succeed True ])
        |> andMap (D.oneOf [ D.at [ "layout", "style" ] D.string, D.succeed "browser" ])
        |> andMap (D.oneOf [ layout "systemTitleBar", D.succeed False ])
        |> andMap (general "startupFolder" D.string)
        |> andMap (general "restoreTabs" D.bool)
        |> andMap (general "keepFilterOnNavigate" D.bool)
        |> andMap (general "confirmDelete" D.bool)
        |> andMap (general "confirmExtensionChange" D.bool)
        |> andMap (layout "menuBar")
        |> andMap (layout "toolbar")
        |> andMap (layout "bookmarkBar")
        |> andMap (layout "tabBar")
        |> andMap (layout "addressBar")
        |> andMap (layout "statusBar")
        |> andMap (sidebar "visible" D.bool)
        |> andMap (sidebar "side" D.string)
        |> andMap (sidebar "width" D.float)
        |> andMap (sidebar "mode" D.string)
        |> andMap (view "columns" (D.list D.string))
        |> andMap (view "sort" (D.list sortKeyDecoder))
        |> andMap (view "foldersFirst" D.bool)
        |> andMap (view "showHidden" D.bool)
        |> andMap (view "showExtensions" D.bool)
        |> andMap (view "dateFormat" D.string)
        |> andMap (D.oneOf [ view "icons" D.string, D.succeed "system" ])


sortKeyDecoder : D.Decoder ( String, Bool )
sortKeyDecoder =
    D.map2 (\column direction -> ( column, direction == "desc" ))
        (D.field "column" D.string)
        (D.field "direction" D.string)


andMap : D.Decoder a -> D.Decoder (a -> b) -> D.Decoder b
andMap =
    D.map2 (|>)
