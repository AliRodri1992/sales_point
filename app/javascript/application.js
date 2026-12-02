// Entry point for the build script in your package.json
import "@hotwired/turbo-rails"
import Swal from "sweetalert2"
import "./controllers"
import { installAutomaticDates } from "./controllers/automatic_dates"
import { installAutomaticSelects } from "./controllers/automatic_selects"
import "./admin/dashboard"
import "./admin/sidebar"
import { installTableActionTooltips } from "./lib/table_action_tooltips"

window.Swal = Swal

installAutomaticSelects()
installAutomaticDates()
installTableActionTooltips()
