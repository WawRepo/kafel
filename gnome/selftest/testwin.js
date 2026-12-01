// The self-test's window: a plain GTK 4 window, so the drag goes through a real Wayland app and its
// title bar. Run: gjs -m testwin.js
import Gtk from 'gi://Gtk?version=4.0';

const app = new Gtk.Application({application_id: 'io.github.wawrepo.kafel.TestWindow'});
app.connect('activate', () => {
    const window = new Gtk.ApplicationWindow({
        application: app,
        title: 'Kafel test window',
        default_width: 480,
        default_height: 320,
    });
    window.set_child(new Gtk.Label({label: 'Kafel test window'}));
    window.present();
});
app.run([]);
