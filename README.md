# Pixavel Preview

See your [Pixavel](https://github.com/prolaxu/pixavel-php) pages on a real phone while you write them. Save a
PHP file, and a second later the phone shows it, with what you had typed still there.

## Install

Android: download `pixavel-preview.apk` from [Releases](https://github.com/prolaxu/pixavel-preview/releases/latest)
on your phone and open it. Android asks once whether you trust an app from there.

iPhone: there is no download, as Apple does not allow one like this. With a Mac, run `flutter run` in this folder.

## Use

On your computer, in your Laravel project (Pixavel 0.3 or newer):

```sh
php artisan pixavel:preview
```

Type the address it shows into the app. Phone and computer have to be on the same Wi-Fi.

- A mistake in a page is shown at the bottom, with its file and line. The last version that worked stays.
- The button at the right edge opens any page by its name, with params such as `id=7`, starts over, or goes to
  another server.
- A Laravel project that only has some pages, and no whole app, gets a list of them.
- Photos, maps, the scanner and videos work here. Widgets of your own do not: add your plugins to
  [`PreviewHost`](lib/preview_host.dart) and build the app yourself.

This app is for writing pages. It also talks to servers without HTTPS, so do not sign in to a real shop with it in
a café.

## Work on it

```sh
flutter test
flutter run
```
