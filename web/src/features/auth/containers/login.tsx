import LoginBackground from "../components/login-background";
import LoginSide from "../components/login-side";
import { ThemeToggle } from "@/src/components/ui/atoms/theme-toggle";
import LoginFormClient from "./login-form-client";

export default function LoginPage() {
  return (
    <div className="flex min-h-dvh flex-1 flex-col selection:bg-primary/15 selection:text-ink lg:flex-row">
      <LoginSide className="lg:sticky lg:top-0 lg:h-dvh lg:w-[26rem] lg:shrink-0 lg:[--rail-pad:3rem] xl:w-[30rem]" />
      <LoginBackground>
        <ThemeToggle
          className="absolute top-3 right-3 z-10 motion-safe:animate-rise sm:top-5 sm:right-5 lg:top-[2.875rem] lg:right-12"
          style={{ animationDelay: "180ms" }}
        />
        <LoginFormClient />
      </LoginBackground>
    </div>
  );
}
