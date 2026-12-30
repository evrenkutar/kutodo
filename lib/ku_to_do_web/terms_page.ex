defmodule KuToDoWeb.TermsPage do
  use Hologram.Page

  route "/terms"
  layout KuToDoWeb.LegalLayout, title: "Service terms"

  def template do
    ~HOLO"""
    <p>Use this service only with an account provided to you by the server operator. Keep your credentials private. Report lost devices, unauthorized access, abuse or complaints to the operator promptly.</p>
    <p>Only enter or import content you have permission to use and share. Respect other people's privacy. Do not use this service for unlawful activity, harassment, unauthorized access or disruption.</p>
    <p>You retain your rights in your content. Allow the operator to store, copy, back up and display it as needed to provide the service. Every list member can share, edit or delete the list. Choose members carefully. Revoking access cannot recall downloaded copies.</p>
    <p>Keep independent copies of important information. Service interruptions, delayed synchronization and missed reminders are possible. Shopping forecasts are estimates. Do not rely on this app for safety-critical decisions.</p>
    <p>The operator may restrict access to protect the service or respond to misuse. Contact the operator to dispute a restriction, request a copy or close your account. Review shared content with other members before deleting it. See <a class="underline" href="/privacy">Privacy and contact</a> for data handling.</p>
    <p>These service terms do not limit mandatory rights or change your software license. See the <a class="underline" href="https://github.com/evrenkutar/kutodo">KuToDo source and license</a>.</p>
    """
  end
end
