"use client";

import { useRouter } from "next/navigation";
import { useQueryClient } from "@tanstack/react-query";
import LoginCard from "../components/login-card";
import { useLogin } from "../hooks/useLogin";
import { WEB_ROLES } from "../utils/webRoles";

export default function LoginFormClient() {
  const router = useRouter();
  const queryClient = useQueryClient();
  const { session, ...login } = useLogin(({ user }) => {
    // A session that expired without signing out leaves the last account's
    // queries behind; never show them to whoever signs in next.
    queryClient.removeQueries();
    router.replace(WEB_ROLES.has(user.role) ? "/dashboard" : "/unauthorized");
  });

  return <LoginCard {...login} redirecting={Boolean(session)} />;
}
